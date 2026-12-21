extends GutTest
## 使用回数制の手札の規則（戦闘シミュレーションの回数制。M4-SIM-001）と、それを支える陣営の手札の増減。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")

const SEED: int = 4242


## 何もせず手番を終える敵。固有行動は使わない。
class PassStrategy extends EnemyStrategy:
	func choose_next_play(_battle: Battle) -> PlayRequest:
		return null

	func choose_pool_saves(_battle: Battle) -> Array[int]:
		return []


static var enemy_action: EnemyAction = EnemyAction.create("test_enemy.nothing", CardKind.ATTACK, [CostSlot.YELLOW], S.DamageAndBarrierEffect.new(0, 0))


func _hand() -> Array[Playable]:
	return [S.red1_damage6, S.blue1_barrier6]


func _side() -> Array[Playable]:
	return [S.red2_damage14, S.yellow_any_no_effect]


func _limits(red1: int = 1, blue1: int = 2) -> Dictionary:
	return {S.red1_damage6.key: red1, S.blue1_barrier6.key: blue1, S.red2_damage14.key: 1, S.yellow_any_no_effect.key: 1}


func _bag() -> Array[int]:
	var bag: Array[int] = []
	for i in 9:
		bag.append(ManaColor.RED)
	return bag


func _session(rule: HeroHandRule) -> BattleSession:
	var hero := CombatantSetup.new(S.HP, _hand(), _bag(), S.DRAW_COUNT, S.MAX_POOL_SIZE)
	var actions: Array[Playable] = [enemy_action]
	var enemy := CombatantSetup.new(S.HP, actions, [ManaColor.YELLOW] as Array[int], 1, 0)
	return BattleSession.create(hero, enemy, PassStrategy.new(), SEED, rule)


func _keys(session: BattleSession) -> Array:
	return session.battle.hero.playables.map(func(p: Playable) -> Variant: return p.key)


func _play_red1(session: BattleSession) -> bool:
	return session.try_play_hero(PlayRequest.new(S.red1_damage6.key, S.ids(session.battle, [ManaColor.RED])))


func _pass_round(session: BattleSession) -> void:
	assert_true(session.try_end_hero_turn([] as Array[int]))
	while session.battle.active_side == Side.ENEMY and not session.battle.is_over():
		session.step_enemy()


func test_it_rejects_missing_or_non_positive_uses_and_duplicate_keys() -> void:
	var missing := {S.red1_damage6.key: 1}
	assert_null(UsageCountHandRule.create(_hand(), _side(), missing))
	assert_null(UsageCountHandRule.create(_hand(), _side(), _limits(0)))
	assert_null(UsageCountHandRule.create(_hand(), _hand(), _limits()))
	assert_push_error_count(3)


func test_a_card_that_uses_its_last_count_leaves_the_hand_at_once() -> void:
	var rule := UsageCountHandRule.create(_hand(), _side(), _limits(1))
	var session := _session(rule)

	assert_true(_play_red1(session))

	assert_eq(_keys(session), [S.blue1_barrier6.key])
	assert_eq(rule.remaining_uses(S.red1_damage6.key), 0)


func test_a_card_with_counts_left_stays_in_the_hand() -> void:
	var rule := UsageCountHandRule.create(_hand(), _side(), _limits(2))
	var session := _session(rule)

	assert_true(_play_red1(session))

	assert_eq(_keys(session), [S.red1_damage6.key, S.blue1_barrier6.key])
	assert_eq(rule.remaining_uses(S.red1_damage6.key), 1)


func test_the_card_is_refilled_from_the_side_in_order_at_the_next_hero_turn_start() -> void:
	var rule := UsageCountHandRule.create(_hand(), _side(), _limits(1))
	var session := _session(rule)
	_play_red1(session)
	assert_eq(_keys(session), [S.blue1_barrier6.key])

	_pass_round(session)

	assert_eq(_keys(session), [S.blue1_barrier6.key, S.red2_damage14.key])
	assert_eq(rule.side_count(), 1)


func test_the_spent_card_cannot_be_played_again() -> void:
	var rule := UsageCountHandRule.create(_hand(), _side(), _limits(1))
	var session := _session(rule)
	_play_red1(session)
	_pass_round(session)

	assert_false(_play_red1(session))


func test_the_hand_stays_smaller_when_the_side_runs_out() -> void:
	var rule := UsageCountHandRule.create(_hand(), [] as Array[Playable], {S.red1_damage6.key: 1, S.blue1_barrier6.key: 2})
	var session := _session(rule)
	_play_red1(session)

	_pass_round(session)

	assert_eq(_keys(session), [S.blue1_barrier6.key])


func test_without_a_rule_the_hand_never_changes() -> void:
	var session := _session(null)

	_play_red1(session)
	_pass_round(session)

	assert_eq(_keys(session), [S.red1_damage6.key, S.blue1_barrier6.key])


func test_a_new_rule_resets_the_counts_per_battle() -> void:
	var first := UsageCountHandRule.create(_hand(), _side(), _limits(1))
	_play_red1(_session(first))
	var second := UsageCountHandRule.create(_hand(), _side(), _limits(1))

	assert_eq(second.remaining_uses(S.red1_damage6.key), 1)


func test_remove_and_add_playable_do_not_change_a_forked_copy() -> void:
	var battle := S.create()
	var copy := battle.hero.copy()

	assert_true(battle.hero.remove_playable(S.red1_damage6.key))

	assert_eq(battle.hero.playables.size(), 4)
	assert_eq(copy.playables.size(), 5)
	assert_false(battle.hero.remove_playable(S.red1_damage6.key))
	assert_true(battle.hero.add_playable(S.red1_damage6))
	assert_false(battle.hero.add_playable(S.red1_damage6))
	assert_eq(battle.hero.playables.back().key, S.red1_damage6.key)
