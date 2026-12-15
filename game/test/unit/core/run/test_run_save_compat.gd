extends GutTest
## 保存例（game/test/fixtures/run_save/）を、同じ状態として読め、同じ内容で書き戻せること。
## 保存形式は版5（#98：有料回復の回数 springPaidHeals を追加。版4は #97：行商人のリロール状態 shopFreeRerollUsed・shopPaidRerolls を追加。版3は #89 の恒久袋のマナの強化 enhancement、版2は #58 の nextCardId）。版1〜版4の保存データは続きから再開できない（VERSION_MISMATCH）ことも確かめる。
## 保存例は、もとはC#版の RunSave.Write で次の状態から作り（敵・カードのIDはゲームの中身のもの）、版2への変更で nextCardId（6）を、版3への変更で恒久袋の各マナに enhancement（"None"）を、版4への変更でリロール状態（map_phase_guard だけ無料使用済み・有料2回、ほかは未使用・0回）を、版5への変更で泉の有料回復回数（map_phase_guard だけ3回、ほかは0回）を加えた：
##   initial_technique … 技・種7・ラン開始直後・プレイ時間83.5秒
##   battle_phase      … 力・種11・4マス目の戦闘の開始前（01勝利後にHPを6失った）
##   map_phase_guard   … 護・種3・6マス進んだマップ復帰時
##   max_seed          … 力・種は符号なし64ビットの最大値・01勝利後のマップ復帰時（乱数の状態が2の63乗を超える）

const R = preload("res://test/unit/core/run/run_test_support.gd")

const DIRECTORY: String = "res://test/fixtures/run_save/"


func _fixture(name: String) -> String:
	var file := FileAccess.open(DIRECTORY + name + ".json", FileAccess.READ)
	assert_not_null(file, "保存例を開けない：" + name)
	return file.get_as_text()


func _load(name: String) -> RunState:
	var result: RunSaveLoad = RunSave.read(_fixture(name), R.save_content())
	assert_eq(result.status, RunSaveStatus.LOADED, "%s：%s" % [name, result.problem])
	return result.run


## 読み書きできる木を、値で比べられる形（符号なし64ビットは10進の文字列）にそろえる。
func _normalized(value: Variant) -> Variant:
	if value is StrictJson.UInt64Literal:
		return "u64:" + value.to_text()
	if value is int and value > 9007199254740991:
		return "u64:%d" % value
	if value is Dictionary:
		var result: Dictionary = {}
		for key in value:
			result[key] = _normalized(value[key])
		return result
	if value is Array:
		return value.map(func(item: Variant) -> Variant: return _normalized(item))
	return value


func _random_text(run: RunState) -> Array:
	var state: RandomState = run.random_state
	return [String.num_uint64(state.s0), String.num_uint64(state.s1), String.num_uint64(state.s2), String.num_uint64(state.s3)]


func test_a_save_right_after_the_run_starts_is_read_as_the_same_state() -> void:
	var run: RunState = _load("initial_technique")

	assert_eq(run.hero.style, CardStyle.TECHNIQUE)
	assert_eq(run.hero.name, "テストの英雄")
	assert_eq(run.hero.appearance, "test_portrait")
	assert_eq(run.hp, 40)
	assert_eq(run.gold, 0)
	assert_eq(run.deck.map(func(c: RunCard) -> String: return c.card), ["basic_attack", "basic_attack", "basic_defense", "basic_support", "branch_art"])
	assert_eq(run.bag.size(), 9)
	assert_eq(run.inscription.condition, "attunement")
	assert_eq(run.inscription.condition_color, ManaColor.YELLOW)
	assert_eq(run.inscription.effect, "starter_next_card_bonus")
	assert_eq(run.map.nodes.size(), 24)
	assert_true(run.route.is_empty())
	assert_null(run.current_encounter)
	assert_eq(run.defeated, 0)
	assert_eq(run.play_time_ticks, 835000000)
	assert_eq(run.phase, RunPhase.MAP)
	assert_eq(_random_text(run), ["7313119443341828442", "11787763644495618806", "1628880994716803987", "11897628587391066272"])


func test_a_save_before_a_battle_is_read_with_the_decided_enemy_and_seed() -> void:
	var run: RunState = _load("battle_phase")

	assert_eq(run.hero.style, CardStyle.POWER)
	assert_eq(run.phase, RunPhase.BATTLE)
	assert_eq(run.hp, 36)
	assert_eq(run.defeated, 1)
	assert_eq(R.keys_of(run.route), ["01-0", "02-0", "03-0", "04-0"])
	assert_eq(run.current_encounter.node.key(), "04-0")
	assert_eq(run.current_encounter.enemy, "faded_hexer")
	assert_eq(String.num_uint64(run.current_encounter.seed_value), "7851706627965289384")
	assert_eq(run.last_normal_enemy, "faded_hexer")
	assert_eq(_random_text(run), ["7720474159790904435", "14024249175646879793", "11160060014113022263", "7780906816806946238"])
	assert_eq(run.create_hero_setup(R.resolve_card).hp, 36)


func test_a_save_on_returning_to_the_map_is_read_with_the_route_and_the_event_node() -> void:
	var run: RunState = _load("map_phase_guard")

	assert_eq(run.hero.style, CardStyle.GUARD)
	assert_eq(run.inscription.condition_color, ManaColor.BLUE)
	assert_eq(run.phase, RunPhase.MAP)
	assert_eq(run.hp, 40)
	assert_eq(run.defeated, 2)
	assert_eq(R.keys_of(run.route), ["01-0", "02-1", "03-1", "04-1", "05-0", "06-1"])
	assert_eq(run.current_encounter.node.key(), "06-1")
	assert_eq(run.current_encounter.enemy, "")
	assert_eq(String.num_uint64(run.current_encounter.seed_value), "1017705575505126376")
	assert_eq(R.node_keys(run.choices), ["07-1"])


func test_values_above_2_to_the_63rd_power_are_read_without_rounding() -> void:
	var run: RunState = _load("max_seed")

	assert_eq(_random_text(run), ["13146287193620027182", "10432277600792203756", "10364182421560281396", "426654647647444328"])
	assert_eq(String.num_uint64(run.current_encounter.seed_value), "4419537024790789695")
	# 読んだ値から続きを進めても、乱数が壊れていないので止まらずに進められる。
	assert_eq(run.finish_event() if run.phase == RunPhase.EVENT else "", "")
	assert_eq(R.move_next(run).id.row, 2)


func test_what_is_written_back_has_the_same_contents_as_the_fixture(name: String = use_parameters(["initial_technique", "battle_phase", "map_phase_guard", "max_seed"])) -> void:
	var original: Variant = StrictJson.parse(_fixture(name))["value"]
	var run: RunState = _load(name)

	var written: Variant = StrictJson.parse(RunSave.write(run))["value"]

	assert_eq(_normalized(written), _normalized(original))


func test_the_written_save_reads_back_and_writing_again_gives_the_same_text(name: String = use_parameters(["initial_technique", "battle_phase", "map_phase_guard", "max_seed"])) -> void:
	var run: RunState = _load(name)
	var text: String = RunSave.write(run)

	var result: RunSaveLoad = RunSave.read(text, R.save_content())

	assert_eq(result.status, RunSaveStatus.LOADED, result.problem)
	assert_eq(RunSave.write(result.run), text)


func test_the_save_has_the_format_name_and_version() -> void:
	var tree: Dictionary = StrictJson.parse(_fixture("initial_technique"))["value"]

	assert_eq(tree["format"], "throne-of-succession.run")
	assert_eq(tree["version"], 5)
	assert_eq(RunSave.FORMAT, tree["format"])
	assert_eq(RunSave.VERSION, tree["version"])


func test_the_keys_and_the_order_the_save_is_written_in_are_the_same_as_the_fixture() -> void:
	var original: Dictionary = StrictJson.parse(_fixture("battle_phase"))["value"]
	var written: Dictionary = StrictJson.parse(RunSave.write(_load("battle_phase")))["value"]

	assert_eq(written.keys(), original.keys())
	assert_eq(written["hero"].keys(), original["hero"].keys())
	assert_eq(written["deck"][0].keys(), original["deck"][0].keys())
	assert_eq(written["map"][0].keys(), original["map"][0].keys())
	assert_eq(written["encounter"].keys(), original["encounter"].keys())


func test_a_version_1_save_is_a_version_mismatch_and_is_not_resumed() -> void:
	var result: RunSaveLoad = RunSave.read(_fixture("version1_initial_technique"), R.save_content())

	assert_eq(result.status, RunSaveStatus.VERSION_MISMATCH)
	assert_null(result.run)


func test_a_version_2_save_is_a_version_mismatch_and_is_not_resumed() -> void:
	var result: RunSaveLoad = RunSave.read(_fixture("version2_initial_technique"), R.save_content())

	assert_eq(result.status, RunSaveStatus.VERSION_MISMATCH)
	assert_null(result.run)


func test_a_version_3_save_is_a_version_mismatch_and_is_not_resumed() -> void:
	var result: RunSaveLoad = RunSave.read(_fixture("version3_initial_technique"), R.save_content())

	assert_eq(result.status, RunSaveStatus.VERSION_MISMATCH)
	assert_null(result.run)


func test_a_version_4_save_is_a_version_mismatch_and_is_not_resumed() -> void:
	var result: RunSaveLoad = RunSave.read(_fixture("version4_initial_technique"), R.save_content())

	assert_eq(result.status, RunSaveStatus.VERSION_MISMATCH)
	assert_null(result.run)


func test_the_fixture_with_the_spring_paid_heals_is_read_with_them() -> void:
	assert_eq(_load("map_phase_guard").spring_paid_heals, 3)
	assert_eq(_load("map_phase_guard").next_spring_price(), 65)
	assert_eq(_load("initial_technique").spring_paid_heals, 0)


func test_the_fixture_with_the_shop_reroll_state_is_read_with_it() -> void:
	var run: RunState = _load("map_phase_guard")

	assert_true(run.shop_free_reroll_used)
	assert_eq(run.shop_paid_rerolls, 2)
	assert_eq(run.next_reroll_price(), 25)
	assert_false(_load("initial_technique").shop_free_reroll_used)


func test_the_fixture_with_enhanced_mana_is_read_with_the_enhancements_and_written_back_the_same() -> void:
	var original: Variant = StrictJson.parse(_fixture("enhanced_bag"))["value"]
	var run: RunState = _load("enhanced_bag")

	assert_eq(run.bag.map(func(m: PermanentMana) -> int: return m.enhancement), [
		ManaEnhancement.ATTACK, ManaEnhancement.NONE, ManaEnhancement.NONE, ManaEnhancement.NONE, ManaEnhancement.DEFENSE,
		ManaEnhancement.NONE, ManaEnhancement.NONE, ManaEnhancement.NONE, ManaEnhancement.NONE])
	assert_eq(_normalized(StrictJson.parse(RunSave.write(run))["value"]), _normalized(original))
