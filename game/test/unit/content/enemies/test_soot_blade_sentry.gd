extends GutTest
## 煤刃の衛兵（HP23・袋は赤2青2・抽選1／プール0・赤1：6ダメージ、青1：バリア3。合法な行動があれば必ず使う）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const T = preload("res://test/unit/content/content_test_support.gd")

var _sentry: EnemyDefinition = EnemyCatalog.soot_blade_sentry


func _action(id: String) -> EnemyAction:
	for playable in _sentry.setup.playables:
		if (playable as EnemyAction).id == id:
			return playable as EnemyAction
	return null


## 衛兵の自ターンの途中（使えるマナを指定）から始める。英雄はテスト用の手札で、HPは40。
func _sentry_turn(available: Array) -> Battle:
	return T.enemy_turn(_sentry, available)


# 期待値はSPECの表から独立に書く。
func test_the_sentry_values_follow_the_spec() -> void:
	var setup: CombatantSetup = _sentry.setup
	var bag: Array = setup.bag_composition.duplicate()
	bag.sort()

	assert_eq(_sentry.name, "煤刃の衛兵")
	assert_eq(setup.hp, 23)
	assert_eq(bag, [ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.BLUE])
	assert_eq(setup.draw_count, 1)
	assert_eq(setup.max_pool_size, 0)
	assert_eq(setup.playables.size(), 2)
	assert_true(setup.reveal_bag_sequence)
	for playable in setup.playables:
		assert_true(playable is EnemyAction)


func test_the_unique_actions_have_the_spec_cost_kind_and_effect() -> void:
	# [ID, 種類, コスト, 払う色, ダメージ, バリア]
	var cases: Array = [
		["soot_blade_sentry.strike", CardKind.ATTACK, CostSlot.RED, ManaColor.RED, 6, 0],
		["soot_blade_sentry.guard", CardKind.DEFENSE, CostSlot.BLUE, ManaColor.BLUE, 0, 3],
	]
	for c in cases:
		var action: EnemyAction = _action(c[0])
		assert_eq(action.kind, c[1])
		assert_eq(action.cost, [c[2]])
		assert_eq(action.usage_limit, UsageLimit.REPEATABLE)

		# 固有行動の数値は効果が持つので、実際に使って英雄のHPと衛兵のバリアの増減で確かめる。
		var battle: Battle = _sentry_turn([c[3]])
		battle.play(PlayRequest.new(action.key, [battle.enemy.available_mana[0].id] as Array[int]))

		assert_eq(battle.hero.hp, S.HP - c[4], c[0])
		assert_eq(battle.enemy.barrier, c[5], c[0])


func test_the_strike_is_direct_damage_of_the_body_and_is_absorbed_by_barrier_as_usual() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"barrier": 4})
	builder.enemy = Builder.CombatantState.new({"hand": _sentry.setup.playables, "draw_count": 1, "max_pool_size": 0, "available": [ManaColor.RED]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new("soot_blade_sentry.strike", [battle.enemy.available_mana[0].id] as Array[int]))

	assert_eq(battle.hero.barrier, 0)
	assert_eq(battle.hero.hp, S.HP - 2)
	assert_eq(battle.enemy.turn_record.plays.size(), 1)
	assert_true(battle.enemy.turn_record.plays[0].body_damage[0].equals(DamageResult.new(4, 2, 0)))


func test_when_there_is_a_legal_action_it_always_picks_it() -> void:
	for c in [[ManaColor.RED, "soot_blade_sentry.strike"], [ManaColor.BLUE, "soot_blade_sentry.guard"]]:
		var battle: Battle = _sentry_turn([c[0]])
		var before: String = S.snapshot(battle)

		var request: PlayRequest = _sentry.strategy.choose_next_play(battle)

		assert_not_null(request)
		assert_eq(request.playable, c[1])
		assert_eq(request.payment, [battle.enemy.available_mana[0].id])
		assert_null(request.choice)
		assert_true(battle.can_play(request))
		# 選ぶだけでは状態を変えない。
		assert_eq(S.snapshot(battle), before)


func test_when_there_is_no_legal_action_it_does_not_force_an_action() -> void:
	# 衛兵の袋に黄はないが、どの色でも合う行動がなければ選ばないことを確かめる。
	assert_null(_sentry.strategy.choose_next_play(_sentry_turn([ManaColor.YELLOW])))


func test_after_acting_and_running_out_of_mana_it_picks_nothing_and_saves_nothing() -> void:
	var battle: Battle = _sentry_turn([ManaColor.RED])

	battle.play(_sentry.strategy.choose_next_play(battle))

	assert_null(_sentry.strategy.choose_next_play(battle))
	assert_eq(_sentry.strategy.choose_pool_saves(battle), [])


func test_in_a_decided_battle_it_picks_no_action() -> void:
	var battle: Battle = T.enemy_turn(_sentry, [ManaColor.RED], 6)
	battle.play(_sentry.strategy.choose_next_play(battle))

	assert_eq(battle.winner, Side.ENEMY)
	assert_null(_sentry.strategy.choose_next_play(battle))
