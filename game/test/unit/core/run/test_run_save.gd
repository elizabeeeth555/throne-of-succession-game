extends GutTest
## 自動保存・中断再開：保存地点、保存と復元、破損・版違いの扱い。

const R = preload("res://test/unit/core/run/run_test_support.gd")
const S = preload("res://test/unit/core/combat/combat_test_support.gd")

const SEEDS: int = 50


func _load(text: String) -> RunState:
	var result: RunSaveLoad = RunSave.read(text, R.save_content())
	assert_eq(result.status, RunSaveStatus.LOADED, result.problem)
	return result.run


## 次の1歩：マップでは指定した枝（なければ最初の枝）へ入り、戦闘・イベントのマスでは終える。
func _advance(run: RunState, lane: int) -> void:
	if run.phase == RunPhase.MAP:
		R.move_next(run, lane)
	else:
		R.clear(run, 3)


## 比較用の状態。保存地点でない段階（イベント中・終了後）も比べられるよう、保存データを使わずに値を並べる。
func _snapshot(run: RunState) -> String:
	var state: RandomState = run.random_state
	var encounter: String = "-"
	if run.current_encounter != null:
		encounter = "%s/%s/%d" % [run.current_encounter.node, run.current_encounter.enemy, run.current_encounter.seed_value]
	return "|".join([
		str(run.hp), str(run.gold), str(run.phase), str(run.outcome), str(run.defeated), run.last_normal_enemy, encounter,
		",".join(R.keys_of(run.route)), "%d/%d/%d/%d" % [state.s0, state.s1, state.s2, state.s3], str(run.play_time_ticks),
	])


## 保存データを読み書きできる木にする。
func _tree(run: RunState) -> Dictionary:
	return StrictJson.parse(RunSave.write(run))["value"]


func _read_tree(tree: Dictionary) -> RunSaveLoad:
	return RunSave.read(StrictJson.stringify(tree), R.save_content())


func _node_of(tree: Dictionary, row: int) -> Dictionary:
	for node in tree["map"]:
		if node["row"] == row:
			return node
	return {}


func test_save_points_are_the_run_start_before_a_battle_and_returning_to_the_map_events_are_not_saved_and_the_end_of_the_run_deletes() -> void:
	var run: RunState = R.start(3)
	assert_eq(RunSave.action_for(run), RunSaveAction.WRITE)

	R.move_next(run)
	assert_eq(run.phase, RunPhase.BATTLE)
	assert_eq(RunSave.action_for(run), RunSaveAction.WRITE)

	R.clear(run)
	assert_eq(RunSave.action_for(run), RunSaveAction.WRITE)

	R.move_next(run)
	assert_eq(run.phase, RunPhase.EVENT)
	assert_eq(RunSave.action_for(run), RunSaveAction.KEEP)

	run.retire()
	assert_eq(RunSave.action_for(run), RunSaveAction.DELETE)


func test_no_save_data_is_made_when_not_at_a_save_point() -> void:
	var run: RunState = R.start()
	R.move_next(run)
	R.clear(run)
	R.move_next(run)

	assert_eq(RunSave.write(run), "")
	run.retire()
	assert_eq(RunSave.write(run), "")
	assert_push_error_count(2)


func test_it_returns_to_the_same_state_from_a_save_right_after_the_run_starts() -> void:
	var run: RunState = R.start(7, CardStyle.TECHNIQUE)
	run.add_play_time(835_000_000)

	var restored: RunState = _load(RunSave.write(run))

	assert_true(restored.hero.equals(run.hero))
	assert_eq(restored.hp, run.hp)
	assert_eq(restored.gold, run.gold)
	assert_eq(restored.deck.map(func(c: RunCard) -> String: return "%d/%s/%s" % [c.id, c.card, c.is_upgraded]), run.deck.map(func(c: RunCard) -> String: return "%d/%s/%s" % [c.id, c.card, c.is_upgraded]))
	assert_eq(restored.reserve.size(), run.reserve.size())
	assert_eq(restored.bag.map(func(m: PermanentMana) -> String: return "%d/%d" % [m.id, m.color]), run.bag.map(func(m: PermanentMana) -> String: return "%d/%d" % [m.id, m.color]))
	assert_true(restored.inscription.equals(run.inscription))
	assert_eq(restored.map.nodes.size(), run.map.nodes.size())
	for i in run.map.nodes.size():
		assert_true(restored.map.nodes[i].equals(run.map.nodes[i]))
	assert_true(restored.route.is_empty())
	assert_null(restored.current_encounter)
	assert_eq(restored.last_normal_enemy, "")
	assert_eq(restored.defeated, 0)
	assert_eq(restored.play_time_ticks, 835_000_000)
	assert_eq(restored.phase, RunPhase.MAP)
	assert_true(restored.random_state.equals(run.random_state))


func test_restoring_from_a_save_before_a_battle_starts_the_battle_without_redrawing_the_decided_enemy_and_seed() -> void:
	var run: RunState = R.start(11)
	R.move_next(run)
	R.clear(run, 6)
	while run.phase != RunPhase.BATTLE:
		R.move_next(run)
		if run.phase == RunPhase.EVENT:
			R.clear(run)

	var restored: RunState = _load(RunSave.write(run))

	assert_eq(restored.phase, RunPhase.BATTLE)
	assert_true(restored.current_encounter.equals(run.current_encounter))
	assert_eq(R.keys_of(restored.route), R.keys_of(run.route))
	assert_eq(restored.last_normal_enemy, run.last_normal_enemy)
	assert_eq(restored.hp, run.hp)
	assert_eq(restored.defeated, run.defeated)
	var expected: CombatantSetup = run.create_hero_setup(R.resolve_card)
	var actual: CombatantSetup = restored.create_hero_setup(R.resolve_card)
	assert_eq(actual.hp, expected.hp)
	assert_eq(actual.bag_composition, expected.bag_composition)
	assert_eq(actual.playables.map(func(p: Playable) -> int: return p.key), expected.playables.map(func(p: Playable) -> int: return p.key))


func test_from_any_save_point_the_same_operations_give_the_same_course() -> void:
	for seed_value in range(1, SEEDS + 1):
		var run: RunState = R.start(seed_value)
		var step: int = 0
		while run.phase != RunPhase.ENDED:
			var lane: int = (seed_value + step) % 3
			if RunSave.action_for(run) == RunSaveAction.WRITE:
				var text: String = RunSave.write(run)
				var restored: RunState = _load(text)
				assert_eq(RunSave.write(restored), text)

				# 戻したランと元のランを同じ操作で1歩進め、同じ状態になること（抽選を引き直さない）。
				_advance(run, lane)
				_advance(restored, lane)
				assert_eq(_snapshot(restored), _snapshot(run))
			else:
				_advance(run, lane)
			step += 1


func test_the_save_data_has_the_format_name_and_version() -> void:
	var tree: Dictionary = _tree(R.start())

	assert_eq(tree["format"], RunSave.FORMAT)
	assert_eq(tree["version"], RunSave.VERSION)


func test_unreadable_save_data_is_treated_as_corrupt(text: String = use_parameters([
		"", "   ", "{", "not json", "[]", "null", "{}",
		'{"format":"other.game","version":1}',
		'{"format":"throne-of-succession.run"}',
		'{"format":"throne-of-succession.run","version":"1"}',
		'{"format":"throne-of-succession.run","version":5}',
		'{"format":"throne-of-succession.run","version":1.5}',
	])) -> void:
	var result: RunSaveLoad = RunSave.read(text, R.save_content())

	assert_eq(result.status, RunSaveStatus.CORRUPT)
	assert_null(result.run)
	assert_ne(result.problem, "")


func test_save_data_of_a_different_version_is_treated_as_a_version_mismatch(version: int = use_parameters([0, 1, 2, 3, 4, 6])) -> void:
	var tree: Dictionary = _tree(R.start())
	tree["version"] = version

	var result: RunSaveLoad = _read_tree(tree)

	assert_eq(result.status, RunSaveStatus.VERSION_MISMATCH)
	assert_null(result.run)


func _tamper(tree: Dictionary, tampering: String) -> void:
	match tampering:
		"必須項目の欠け":
			tree.erase("hp")
		"知らない項目":
			tree["extra"] = 1
		"nullを許さない項目のnull":
			tree["hero"]["name"] = null
		"数でない値":
			tree["gold"] = "many"
		"定義にない段階の名前":
			tree["phase"] = "Shop"
		"定義にない色の数値":
			tree["bag"][0]["color"] = 9
		"白を恒久袋の色に":
			tree["bag"][0]["color"] = "White"
		"定義にない強化名":
			tree["bag"][0]["enhancement"] = "Poison"
		"強化の欠け":
			tree["bag"][0].erase("enhancement")
		"強化がnull":
			tree["bag"][0]["enhancement"] = null
		"定義にないカード":
			tree["deck"][0]["card"] = "unknown_card"
		"書式の正しくないID":
			tree["deck"][0]["card"] = "Not An Id"
		"デッキの空の要素":
			tree["deck"][0] = null
		"HPが0":
			tree["hp"] = 0
		"HPが最大超え":
			tree["hp"] = RunState.MAX_HP + 1
		"所持金が負":
			tree["gold"] = -1
		"デッキの枚数違い":
			tree["deck"].remove_at(0)
		"同じ個体IDのカード":
			tree["deck"][1]["id"] = tree["deck"][0]["id"]
		"空の恒久袋":
			tree["bag"] = []
		"定義にない刻印":
			tree["inscription"]["effect"] = "unknown_effect"
		"マスの種類の書き換え":
			_node_of(tree, 9)["kind"] = "HealingSpring"
		"エリートの敵の書き換え":
			_node_of(tree, 10)["enemy"] = R.KING
		"マスの欠け":
			tree["map"].remove_at(tree["map"].size() - 1)
		"つながらない道順":
			tree["route"][0]["row"] = 2
		"確定内容と現在地の食い違い":
			tree["encounter"]["row"] = 2
		"候補にない通常戦の敵":
			tree["encounter"]["enemy"] = R.KING
		"イベント中の段階":
			tree["phase"] = "Event"
		"撃破数の食い違い":
			tree["defeated"] = 0
		"乱数の状態がすべて0":
			tree["random"] = [0, 0, 0, 0]
		"乱数の状態の数の違い":
			tree["random"].remove_at(0)
		"負のプレイ時間":
			tree["playTimeTicks"] = -1
		"次のカードの個体IDが所持IDと重なる":
			tree["nextCardId"] = 5
		"次のカードの個体IDが負":
			tree["nextCardId"] = -1
		"次のカードの個体IDが数でない":
			tree["nextCardId"] = "6"
		"所持カードが上限超過":
			for i in 5:
				tree["reserve"].append({"id": 6 + i, "card": "c_power_%d" % i, "upgraded": false})
			tree["nextCardId"] = 11
		"有料リロール回数が負":
			tree["shopFreeRerollUsed"] = true
			tree["shopPaidRerolls"] = -1
		"無料リロール未使用で有料回数あり":
			tree["shopPaidRerolls"] = 1
		"無料リロール状態が真偽値でない":
			tree["shopFreeRerollUsed"] = 1
		"有料リロール回数が数でない":
			tree["shopPaidRerolls"] = "2"
		"リロール状態の欠け":
			tree.erase("shopPaidRerolls")
		"泉の有料回復回数が負":
			tree["springPaidHeals"] = -1
		"泉の有料回復回数が数でない":
			tree["springPaidHeals"] = "2"
		"泉の有料回復回数の欠け":
			tree.erase("springPaidHeals")
		"同名カードが3枚":
			tree["reserve"].append({"id": 6, "card": "basic_attack", "upgraded": false})
			tree["nextCardId"] = 7
		"符号なし64ビットを超える種":
			tree["encounter"]["seed"] = StrictJson.parse("18446744073709551616")["value"]
		"小数で書かれた整数":
			tree["hp"] = 40.5
		_:
			fail_test("未知の改ざん：" + tampering)


func test_save_data_with_broken_contents_is_treated_as_corrupt_and_does_not_raise_errors(tampering: String = use_parameters([
		"必須項目の欠け", "知らない項目", "nullを許さない項目のnull", "数でない値", "定義にない段階の名前", "定義にない色の数値", "白を恒久袋の色に", "定義にない強化名", "強化の欠け", "強化がnull", "定義にないカード",
		"書式の正しくないID", "デッキの空の要素", "HPが0", "HPが最大超え", "所持金が負", "デッキの枚数違い", "同じ個体IDのカード", "空の恒久袋",
		"定義にない刻印", "マスの種類の書き換え", "エリートの敵の書き換え", "マスの欠け", "つながらない道順", "確定内容と現在地の食い違い",
		"候補にない通常戦の敵", "イベント中の段階", "撃破数の食い違い", "乱数の状態がすべて0", "乱数の状態の数の違い", "負のプレイ時間",
		"符号なし64ビットを超える種", "小数で書かれた整数", "次のカードの個体IDが所持IDと重なる", "次のカードの個体IDが負",
		"次のカードの個体IDが数でない", "所持カードが上限超過", "同名カードが3枚",
		"有料リロール回数が負", "無料リロール未使用で有料回数あり", "無料リロール状態が真偽値でない", "有料リロール回数が数でない", "リロール状態の欠け",
		"泉の有料回復回数が負", "泉の有料回復回数が数でない", "泉の有料回復回数の欠け",
	])) -> void:
	var run: RunState = R.start(5)
	R.move_next(run)
	R.clear(run)
	var tree: Dictionary = _tree(run)
	_tamper(tree, tampering)

	var result: RunSaveLoad = _read_tree(tree)

	assert_eq(result.status, RunSaveStatus.CORRUPT, tampering)
	assert_null(result.run)
	assert_ne(result.problem, "")


func test_an_enhanced_permanent_mana_is_saved_restored_and_written_back_the_same() -> void:
	var run: RunState = R.start(5)
	R.move_next(run)
	var tree: Dictionary = _tree(run)
	tree["bag"][0]["enhancement"] = "Attack"
	tree["bag"][4]["enhancement"] = "Defense"

	var loaded: RunSaveLoad = _read_tree(tree)

	assert_eq(loaded.status, RunSaveStatus.LOADED, loaded.problem)
	assert_eq(loaded.run.bag[0].enhancement, ManaEnhancement.ATTACK)
	assert_eq(loaded.run.bag[4].enhancement, ManaEnhancement.DEFENSE)
	assert_eq(loaded.run.bag[1].enhancement, ManaEnhancement.NONE)
	var written: String = RunSave.write(loaded.run)
	assert_eq(StrictJson.parse(written)["value"]["bag"][0]["enhancement"], "Attack")
	assert_eq(RunSave.write(_load(written)), written)


func test_the_battle_bag_is_made_from_the_permanent_bag_including_the_enhancements() -> void:
	var run: RunState = R.start(5)
	R.move_next(run)
	assert_eq(run.phase, RunPhase.BATTLE)
	var tree: Dictionary = _tree(run)
	tree["bag"][0]["enhancement"] = "Attack"
	tree["bag"][3]["enhancement"] = "Defense"
	var restored: RunState = _read_tree(tree).run

	var setup: CombatantSetup = restored.create_hero_setup(R.resolve_card)

	assert_eq(setup.bag_composition.size(), 9)
	assert_eq(setup.bag_composition[0], BagToken.normal(restored.bag[0].color, ManaEnhancement.ATTACK))
	assert_eq(setup.bag_composition[3], BagToken.normal(restored.bag[3].color, ManaEnhancement.DEFENSE))
	assert_eq(setup.bag_composition[1], restored.bag[1].color)
	# 戦闘の袋は、強化つきの個体を補充用構成に持つ（抽選した個体は強化つきの実マナになる）。
	var battle: Battle = Battle.start(setup, S.setup(), S.ScriptedRandom.new())
	assert_not_null(battle)
	assert_eq(battle.hero.bag.enhanced_count() + battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.enhancement != ManaEnhancement.NONE).size(), 2)


func test_a_new_run_has_no_enhanced_mana() -> void:
	var run: RunState = R.start(5)

	for mana in run.bag:
		assert_eq(mana.enhancement, ManaEnhancement.NONE)


func test_the_shop_reroll_state_and_upgraded_cards_are_saved_restored_and_written_back_the_same() -> void:
	var run: RunState = R.start(5)
	run.shop_free_reroll_used = true
	run.shop_paid_rerolls = 3

	var restored: RunState = _load(RunSave.write(run))

	assert_true(restored.shop_free_reroll_used)
	assert_eq(restored.shop_paid_rerolls, 3)
	assert_eq(restored.next_reroll_price(), 40)
	assert_eq(RunSave.write(restored), RunSave.write(run))
	var tree: Dictionary = _tree(run)
	assert_eq(tree["shopFreeRerollUsed"], true)
	assert_eq(tree["shopPaidRerolls"], 3)


func test_a_new_run_has_its_free_reroll_unused() -> void:
	var run: RunState = R.start(5)

	assert_false(run.shop_free_reroll_used)
	assert_eq(run.shop_paid_rerolls, 0)
	assert_eq(_tree(run)["shopFreeRerollUsed"], false)
	assert_eq(_tree(run)["shopPaidRerolls"], 0)


func test_the_spring_paid_heal_count_is_saved_restored_and_written_back_the_same() -> void:
	var run: RunState = R.start(5)
	run.spring_paid_heals = 4

	var restored: RunState = _load(RunSave.write(run))

	assert_eq(restored.spring_paid_heals, 4)
	assert_eq(restored.next_spring_price(), 90)
	assert_eq(RunSave.write(restored), RunSave.write(run))
	assert_eq(_tree(run)["springPaidHeals"], 4)


func test_a_new_run_has_no_paid_heals() -> void:
	var run: RunState = R.start(5)

	assert_eq(run.spring_paid_heals, 0)
	assert_eq(_tree(run)["springPaidHeals"], 0)
