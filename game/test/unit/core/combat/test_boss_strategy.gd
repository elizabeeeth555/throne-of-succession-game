extends GutTest
## 汎用ボスAI：合法候補の探索・共通状態遷移による仮実行・評価、非公開情報を見ないこと、探索上限。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")

static var any_attack6: CardInstance = _card(21, "any_attack6", CardKind.ATTACK, [CostSlot.ANY], 6, 0)
static var any_barrier6: CardInstance = _card(22, "any_barrier6", CardKind.DEFENSE, [CostSlot.ANY], 0, 6)

var strategy := BossStrategy.new()


static func _card(id: int, card_name: String, kind: int, cost: Array[int], damage: int, barrier: int) -> CardInstance:
	return CardInstance.new(id, CardDefinition.create("test_%s" % card_name, card_name, kind, CardStyle.COMMON, cost, S.DamageAndBarrierEffect.new(damage, barrier)), false)


## 敵の自ターンの途中。英雄はテスト用の手札で、敵は hand を持つ（抽選数は当ターン抽選分の個数に合わせる）。
func _enemy_turn(hand: Array[Playable], available: Array, hero_hp: int = S.HP, carried: Array = [], hero_hand: Variant = null, random: RandomSource = null) -> Battle:
	var builder := Builder.new()
	builder.active_side = Side.ENEMY
	builder.hero = Builder.CombatantState.new({"hp": hero_hp, "hand": hero_hand if hero_hand != null else S.hand()})
	builder.enemy = Builder.CombatantState.new({"hand": hand, "available": available, "carried": carried, "draw_count": maxi(S.DRAW_COUNT, available.size())})
	builder.random = random if random != null else S.ScriptedRandom.new()
	return builder.build()


## 選び方に従って敵の自ターンを終えるまで進め、使ったものを順に返す。
func _run_turn(battle: Battle, chooser: EnemyStrategy) -> Array:
	var played: Array = []
	while not battle.is_over() and battle.active_side == Side.ENEMY:
		var request: PlayRequest = chooser.choose_next_play(battle)
		if request == null:
			break
		assert_true(battle.can_play(request))
		battle.play(request)
		played.append(request.playable)
	return played


func test_it_chooses_the_sequence_that_decides_the_battle_if_there_is_one() -> void:
	var battle: Battle = _enemy_turn(S.hand(), [ManaColor.RED, ManaColor.RED], 14)

	var request: PlayRequest = strategy.choose_next_play(battle)

	assert_eq(request.playable, S.red2_damage14.key)
	battle.play(request)
	assert_eq(battle.winner, Side.ENEMY)


func test_with_one_mana_and_only_one_of_attack_or_defense_usable_it_chooses_the_attack() -> void:
	var hand_cards: Array[Playable] = [any_attack6, any_barrier6]
	var battle: Battle = _enemy_turn(hand_cards, [ManaColor.BLUE])

	assert_eq(_run_turn(battle, strategy), [any_attack6.key])


func test_it_chooses_the_sequence_that_uses_everything_and_wastes_no_usable_colored_mana() -> void:
	var battle: Battle = _enemy_turn(S.hand(), [ManaColor.RED, ManaColor.RED, ManaColor.BLUE], S.HP, [ManaColor.RED])

	var played: Array = _run_turn(battle, strategy)

	# 赤3で6ダメージと14ダメージの両方、青でバリア6。
	assert_eq(battle.hero.hp, S.HP - 20)
	assert_eq(battle.enemy.barrier, 6)
	assert_eq(played.size(), 3)


func test_it_does_not_throw_away_savable_mana_with_an_effectless_use() -> void:
	var battle: Battle = _enemy_turn(S.hand(), [ManaColor.YELLOW, ManaColor.YELLOW])

	assert_null(strategy.choose_next_play(battle))
	assert_eq(strategy.choose_pool_saves(battle).size(), 2)


func test_without_a_legal_use_it_ends_the_turn_without_using() -> void:
	var battle: Battle = _enemy_turn(S.hand(), [ManaColor.YELLOW])

	assert_null(strategy.choose_next_play(battle))


func test_choosing_changes_neither_the_battle_state_nor_the_random() -> void:
	var random := S.ScriptedRandom.new()
	var battle: Battle = _enemy_turn(S.hand(), [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW], S.HP, [], null, random)
	var before: String = S.snapshot(battle)

	strategy.choose_next_play(battle)
	strategy.choose_pool_saves(battle)

	assert_eq(S.snapshot(battle), before)
	assert_eq(random.calls, 0)


func test_the_same_state_gives_the_same_sequence() -> void:
	var colors: Array = [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW, ManaColor.RED]
	var first: Array = _run_turn(_enemy_turn(S.hand(), colors), strategy)
	var second: Array = _run_turn(_enemy_turn(S.hand(), colors), BossStrategy.new())

	assert_eq(first, second)


func test_it_chooses_the_same_sequence_if_the_public_state_is_the_same_whatever_the_heros_hand_and_the_random() -> void:
	var mana: Array = [ManaColor.RED, ManaColor.BLUE, ManaColor.RED]
	var other_hand: Array[Playable] = [any_attack6, any_barrier6]
	var with_test_hand: Battle = _enemy_turn(S.hand(), mana, S.HP, [], null, DeterministicRandom.from_seed(1))
	var with_other_hand: Battle = _enemy_turn(S.hand(), mana, S.HP, [], other_hand, DeterministicRandom.from_seed(99))

	assert_eq(_run_turn(with_test_hand, strategy), _run_turn(with_other_hand, strategy))


func test_saves_prefer_colors_with_more_color_slots_from_unused_draws_up_to_the_pool_limit() -> void:
	# テスト用の手札の色枠は赤3・青2・黄1。持ち越した赤は再保存できない。
	var battle: Battle = _enemy_turn(S.hand(), [ManaColor.YELLOW, ManaColor.BLUE, ManaColor.RED], S.HP, [ManaColor.RED])
	var by_id: Dictionary = {}
	for mana in battle.enemy.available_mana:
		by_id[mana.id] = mana

	var saves: Array[int] = strategy.choose_pool_saves(battle)

	assert_eq(saves.map(func(id: int) -> int: return by_id[id].color), [ManaColor.RED, ManaColor.BLUE])
	for id in saves:
		assert_false(by_id[id].is_carried)
	assert_eq(battle.end_turn(saves), "")


func test_even_if_cut_off_by_the_search_limit_it_chooses_a_legal_use_or_ending_without_using() -> void:
	var mana: Array = [ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]

	# 仮に使える回数が0なら、使わずに自ターンを終える。
	assert_null(BossStrategy.new(0, BossStrategy.DEFAULT_MAX_DEPTH).choose_next_play(_enemy_turn(S.hand(), mana)))

	# 回数・深さを絞っても、選んだものは合法。
	for limits in [[1, 12], [3, 12], [50, 1], [50, 2]]:
		var battle: Battle = _enemy_turn(S.hand(), mana)
		var played: Array = _run_turn(battle, BossStrategy.new(limits[0], limits[1]))
		assert_false(played.is_empty())


func test_it_chooses_nothing_after_the_decision() -> void:
	var battle: Battle = _enemy_turn(S.hand(), [ManaColor.RED], 6)
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_null(strategy.choose_next_play(battle))
	assert_true(strategy.choose_pool_saves(battle).is_empty())
