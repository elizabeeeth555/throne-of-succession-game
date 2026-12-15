extends GutTest
## 灰鐘の司祭（エリート）の値・固有行動・蓄力・特性「砕鐘の儀」（SPEC M4-ENEMY-002）。期待値はSPECの文から独立に書く。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")
const T = preload("res://test/unit/content/content_test_support.gd")

const R = ManaColor.RED
const B = ManaColor.BLUE
const Y = ManaColor.YELLOW

var _priest: EnemyDefinition = EnemyCatalog.ash_bell_priest
var _hand: Array[Playable] = []


func before_each() -> void:
	# 英雄の手札：斬撃（ID1〜6）と重撃（ID20）。
	_hand = []
	for id in range(1, 7):
		_hand.append(C.instance(id, CardCatalog.slash))
	_hand.append(C.instance(20, CardCatalog.heavy_blow))


func _toll() -> Playable:
	return _priest.setup.playables[0]


func _chime() -> Playable:
	return _priest.setup.playables[1]


func _state(battle: Battle) -> BellRitualPending:
	return battle.enemy.find_pending_effect(PendingEffectKeys.BELL_RITUAL) as BellRitualPending


## 司祭の自ターンの途中。状態は蓄力 charge・削られたバリア shattered、英雄のHPは100。
func _priest_turn(available: Array, charge: int = 0, shattered: int = 0) -> Battle:
	var setup: CombatantSetup = _priest.setup
	var builder := Builder.new()
	builder.active_side = Side.ENEMY
	builder.hero = Builder.CombatantState.new({"hp": 100})
	builder.enemy = Builder.CombatantState.new({
		"hp": setup.hp,
		"barrier": 20,
		"hand": setup.playables,
		"traits": setup.traits,
		"available": available,
		"draw_count": maxi(1, available.size()),
		"max_pool_size": 0,
		"bag_composition": setup.bag_composition,
		"reveal_bag_sequence": true,
		"pending_effects": [BellRitualPending.new(charge, shattered)],
	})
	return builder.build()


## 英雄の自ターンの途中。司祭はバリア20・状態つき。
func _hero_turn(available: Array, charge: int = 0, shattered: int = 0, priest_hp: int = 40, priest_barrier: int = 20) -> Battle:
	var setup: CombatantSetup = _priest.setup
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hp": 100, "hand": _hand, "available": available, "draw_count": maxi(3, available.size())})
	builder.enemy = Builder.CombatantState.new({
		"hp": priest_hp,
		"barrier": priest_barrier,
		"hand": setup.playables,
		"traits": setup.traits,
		"draw_count": 1,
		"max_pool_size": 0,
		"bag_composition": setup.bag_composition,
		"reveal_bag_sequence": true,
		"pending_effects": [BellRitualPending.new(charge, shattered)],
	})
	return builder.build()


func _card(id: int) -> Playable:
	for card in _hand:
		if card.key == id:
			return card
	return null


## 英雄が斬撃（指定のID）を赤1個で使う。
func _slash(battle: Battle, id: int) -> void:
	C.play(battle, _card(id), [R])


func test_the_values_follow_the_spec() -> void:
	var setup: CombatantSetup = _priest.setup
	var bag: Array = setup.bag_composition.duplicate()
	bag.sort()

	assert_eq(_priest.name, "灰鐘の司祭")
	assert_eq(setup.hp, 40)
	assert_eq(bag, [R, Y, Y])
	assert_eq(setup.draw_count, 1)
	assert_eq(setup.max_pool_size, 0)
	assert_true(setup.reveal_bag_sequence)
	assert_true(setup.traits[0] is BellRitualTrait)
	assert_eq(_toll().cost, [CostSlot.RED])
	assert_eq(_chime().cost, [CostSlot.YELLOW])
	assert_eq(BellRitualPending.MAX_CHARGE, 3)


func test_the_battle_start_sets_barrier_20_and_zero_charge() -> void:
	var battle := Battle.start(T.hero_setup(CardStyle.POWER), _priest.setup, DeterministicRandom.from_seed(1))

	assert_eq(battle.enemy.barrier, 20)
	assert_eq(_state(battle).charge, 0)
	assert_eq(_state(battle).shattered, 0)
	assert_eq(battle.hero.barrier, 0)


func test_yellow_deals_4_damage_and_adds_1_charge_up_to_the_cap_of_3() -> void:
	var battle: Battle = _priest_turn([Y, Y, Y, Y, Y])

	for expected in [1, 2, 3, 3, 3]:
		C.play(battle, _chime(), [Y])
		assert_eq(_state(battle).charge, expected)

	assert_eq(battle.hero.hp, 100 - 4 * 5)


func test_red_deals_6_plus_12_per_charge_and_resets_the_charge() -> void:
	for case in [[0, 6], [1, 18], [2, 30], [3, 42]]:
		var battle: Battle = _priest_turn([R], case[0])

		C.play(battle, _toll(), [R])

		assert_eq(battle.hero.hp, 100 - case[1], "蓄力%d" % case[0])
		assert_eq(_state(battle).charge, 0)


func test_chime_then_toll_in_one_turn_uses_the_new_charge() -> void:
	var battle: Battle = _priest_turn([Y, R])

	C.play(battle, _chime(), [Y])
	C.play(battle, _toll(), [R])

	assert_eq(battle.hero.hp, 100 - 4 - 18)
	assert_eq(_state(battle).charge, 0)


func test_the_barrier_is_reset_to_20_at_the_start_of_each_priest_turn_and_the_charge_is_kept() -> void:
	var battle: Battle = _hero_turn([], 2, 15, 40, 3)

	battle.end_turn([])

	assert_eq(battle.active_side, Side.ENEMY)
	assert_eq(battle.enemy.barrier, 20)
	assert_eq(_state(battle).charge, 2)
	assert_eq(_state(battle).shattered, 0)


func test_the_barrier_is_not_carried_over_it_is_reset_even_when_it_was_intact() -> void:
	var battle: Battle = _hero_turn([], 0, 0, 40, 20)

	battle.end_turn([])

	assert_eq(battle.enemy.barrier, 20)


func test_every_10_barrier_removed_lowers_charge_by_1_and_deals_8_damage_to_the_priest() -> void:
	var battle: Battle = _hero_turn([R, R, R, R, R], 3)

	_slash(battle, 1)
	assert_eq(battle.enemy.barrier, 15)
	assert_eq(_state(battle).charge, 3)
	assert_eq(battle.enemy.hp, 40)

	_slash(battle, 2)
	# 累計10：蓄力3→2、HPに8ダメージ（バリアは削られない）。
	assert_eq(battle.enemy.barrier, 10)
	assert_eq(_state(battle).charge, 2)
	assert_eq(battle.enemy.hp, 32)

	_slash(battle, 3)
	_slash(battle, 4)
	# 累計20：蓄力2→1、HPに8ダメージ。
	assert_eq(battle.enemy.barrier, 0)
	assert_eq(_state(battle).charge, 1)
	assert_eq(battle.enemy.hp, 24)


func test_the_10_and_20_thresholds_each_fire_once_per_barrier_grant() -> void:
	var battle: Battle = _hero_turn([R, R, R, R, R, R], 3)
	for id in [1, 2, 3, 4]:
		_slash(battle, id)
	assert_eq(_state(battle).charge, 1)
	assert_eq(battle.enemy.hp, 24)

	# バリアが尽きた後の攻撃はHPに通るだけで、閾値は再び働かない。
	_slash(battle, 5)

	assert_eq(battle.enemy.hp, 24 - 5)
	assert_eq(_state(battle).charge, 1)
	assert_eq(_state(battle).shattered, 20)


func test_a_threshold_crossed_in_the_middle_of_a_hit_counts_the_barrier_removed_only() -> void:
	# 重撃11：バリア20→9（累計11）で1つ目の閾値。もう1回で累計20（2つ目）、バリアを超えた2はHPへ。
	var battle: Battle = _hero_turn([R, R, R, R], 3)

	C.play(battle, _card(20), [R, R])
	assert_eq(battle.enemy.barrier, 9)
	assert_eq(_state(battle).charge, 2)
	assert_eq(battle.enemy.hp, 32)

	C.play(battle, _card(1), [R])
	C.play(battle, _card(2), [R])

	assert_eq(battle.enemy.barrier, 0)
	assert_eq(_state(battle).shattered, 20)
	assert_eq(_state(battle).charge, 1)
	assert_eq(battle.enemy.hp, 32 - 8 - 1)


func test_both_thresholds_crossed_by_one_hit_are_resolved_together() -> void:
	var battle: Battle = _hero_turn([R], 3)
	var context := DamageContext.create(Side.HERO, null, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)

	var result: DamageResult = battle.apply_damage(Side.ENEMY, 25, context)

	assert_eq(result.barrier_damage, 20)
	assert_eq(result.hp_damage, 5)
	assert_eq(_state(battle).charge, 1)
	assert_eq(battle.enemy.hp, 40 - 5 - 16)


func test_the_charge_does_not_go_below_zero() -> void:
	var battle: Battle = _hero_turn([R, R], 1)
	var context := DamageContext.create(Side.HERO, null, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)

	battle.apply_damage(Side.ENEMY, 20, context)

	assert_eq(_state(battle).charge, 0)
	assert_eq(battle.enemy.hp, 40 - 16)


func test_barrier_changes_that_are_not_removals_by_the_hero_are_not_counted() -> void:
	var battle: Battle = _hero_turn([R], 3)
	var bypass := DamageContext.create(Side.HERO, null, DamageOrigin.INDEPENDENT, DamageMitigation.IGNORE_BARRIER)

	# バリア無視の直接HPダメージはバリアを減らさないので数えない。
	battle.apply_damage(Side.ENEMY, 12, bypass)

	assert_eq(battle.enemy.barrier, 20)
	assert_eq(_state(battle).shattered, 0)
	assert_eq(_state(battle).charge, 3)
	assert_eq(battle.enemy.hp, 28)


func test_the_priest_hp_loss_does_not_add_to_the_count_and_can_defeat_the_priest() -> void:
	var battle: Battle = _hero_turn([R, R], 3, 5, 8, 15)

	_slash(battle, 1)

	# 累計5→10：HPに8ダメージで司祭が倒れ、英雄の勝利。
	assert_eq(battle.enemy.hp, 0)
	assert_eq(battle.winner, Side.HERO)


func test_the_threshold_count_is_reset_by_the_next_barrier_grant() -> void:
	var battle: Battle = _hero_turn([R, R, R], 3)
	_slash(battle, 1)
	_slash(battle, 2)
	assert_eq(_state(battle).charge, 2)
	battle.end_turn([])
	assert_eq(battle.enemy.barrier, 20)

	# 司祭の自ターン開始後は新しい付与：英雄の次の自ターンでまた10・20の閾値が働く。
	battle.end_turn([])
	assert_eq(battle.active_side, Side.HERO)
	assert_eq(_state(battle).shattered, 0)
	var context := DamageContext.create(Side.HERO, null, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)
	battle.apply_damage(Side.ENEMY, 10, context)

	assert_eq(_state(battle).charge, 1)


func test_the_strategy_uses_the_legal_action_for_each_drawn_mana() -> void:
	for color in [Y, R]:
		var battle: Battle = _priest_turn([color])

		var request: PlayRequest = _priest.strategy.choose_next_play(battle)

		assert_not_null(request)
		assert_true(battle.play(request).is_ok())
		assert_null(_priest.strategy.choose_next_play(battle))
		assert_eq(_priest.strategy.choose_pool_saves(battle).size(), 0)


func test_a_battle_against_the_priest_ends_in_a_decision_and_the_charge_builds_up() -> void:
	var charged: bool = false
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		for seed_value in range(1, 11):
			var battle := Battle.start(T.hero_setup(style), _priest.setup, DeterministicRandom.from_seed(seed_value))
			var step: int = 0
			while step < T.MAX_STEPS and not battle.is_over():
				step += 1
				if battle.active_side == Side.HERO:
					T.hero_step(battle)
					continue
				var request: PlayRequest = _priest.strategy.choose_next_play(battle)
				if request != null:
					assert_true(battle.play(request).is_ok())
					charged = charged or _state(battle).charge > 0
				else:
					assert_eq(battle.end_turn(_priest.strategy.choose_pool_saves(battle)), "")
			assert_true(battle.is_over(), "style %d seed %d" % [style, seed_value])

	assert_true(charged)
