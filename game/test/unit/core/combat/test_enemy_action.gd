extends GutTest
## 固有行動（通常敵・エリートは固有行動。マナが許す限り同じ行動を反復可能）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")

static var red_damage6: EnemyAction = EnemyAction.create("test_enemy.red_damage6", CardKind.ATTACK, [CostSlot.RED], S.DamageAndBarrierEffect.new(6, 0))
static var blue_barrier3: EnemyAction = EnemyAction.create("test_enemy.blue_barrier3", CardKind.DEFENSE, [CostSlot.BLUE], S.ActionEffect.new(func(context: EffectContext) -> void: context.gain_barrier(3)))


## 合法性の判定で受け取った使用の内容を渡す効果。
class UsageRecordingEffect extends CardEffect:
	var _on_check: Callable

	func _init(on_check: Callable) -> void:
		_on_check = on_check

	func find_error(usage: Usage) -> String:
		_on_check.call(usage)
		return ""


## 固有行動を持つ敵の自ターンの途中（抽選2・プール上限0）から始める。
func _create_enemy_turn(available: Array) -> Battle:
	var enemy_hand: Array[Playable] = [red_damage6, blue_barrier3]
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"hand": enemy_hand, "draw_count": 2, "max_pool_size": 0, "available": available})
	builder.active_side = Side.ENEMY
	return builder.build()


func test_an_action_can_be_used_any_number_of_times_in_a_turn_as_mana_allows() -> void:
	var battle: Battle = _create_enemy_turn([ManaColor.RED, ManaColor.RED])
	var red: Array[int] = S.ids(battle, [ManaColor.RED, ManaColor.RED])

	battle.play(PlayRequest.new(red_damage6.id, [red[0]]))
	assert_true(battle.can_play(PlayRequest.new(red_damage6.id, [red[1]])))
	battle.play(PlayRequest.new(red_damage6.id, [red[1]]))

	assert_eq(battle.hero.hp, S.HP - 12)
	assert_true(battle.enemy.available_mana.is_empty())
	# マナがなくなれば使えない。
	assert_false(battle.can_play(PlayRequest.new(red_damage6.id, [red[0]])))


func test_a_card_unlike_an_action_can_be_used_once_per_individual_per_turn() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED, ManaColor.RED]})
	var battle: Battle = builder.build()
	var red: Array[int] = S.ids(battle, [ManaColor.RED, ManaColor.RED])

	battle.play(PlayRequest.new(S.red1_damage6.id, [red[0]]))

	assert_false(battle.can_play(PlayRequest.new(S.red1_damage6.id, [red[1]])))


func test_an_action_use_records_the_used_payment_and_body_damage_in_the_history() -> void:
	var battle: Battle = _create_enemy_turn([ManaColor.RED, ManaColor.BLUE])
	var red: Array[int] = S.ids(battle, [ManaColor.RED])
	var blue: Array[int] = S.ids(battle, [ManaColor.BLUE])

	battle.play(PlayRequest.new(red_damage6.id, red))
	battle.play(PlayRequest.new(blue_barrier3.id, blue))

	var plays: Array[PlayRecord] = battle.enemy.turn_record.plays
	assert_eq(plays.size(), 2)
	assert_same(plays[0].used, red_damage6)
	assert_eq(plays[0].kind(), CardKind.ATTACK)
	assert_eq(S.ids_of(plays[0].paid), red)
	assert_eq(plays[0].body_damage.map(func(d: DamageResult) -> String: return str(d)), [str(DamageResult.new(0, 6, 0))])
	assert_same(plays[1].used, blue_barrier3)
	assert_eq(plays[1].kind(), CardKind.DEFENSE)
	assert_true(plays[1].body_damage.is_empty())
	assert_eq(battle.enemy.turn_record.barrier_gained, 3)
	assert_eq(battle.enemy.barrier, 3)
	assert_true(battle.hero.turn_record.plays.is_empty())


func test_the_damage_context_of_an_action_has_the_source_side_the_action_and_its_kind() -> void:
	var battle: Battle = _create_enemy_turn([ManaColor.RED])
	var notified: Array = []
	battle.damage_taken.connect(func(context: DamageContext, _result: DamageResult, _target: int) -> void: notified.append(context))

	battle.play(PlayRequest.new(red_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(notified.size(), 1)
	var context: DamageContext = notified[0]
	assert_eq(context.source, Side.ENEMY)
	assert_same(context.source_playable, red_damage6)
	assert_eq(context.card_kind(), CardKind.ATTACK)
	assert_true(context.is_direct())


func test_the_acting_side_is_passed_to_an_actions_effect_as_the_enemy() -> void:
	var checked: Array = [null]
	var action: EnemyAction = EnemyAction.create("test_enemy.record", CardKind.SUPPORT, [CostSlot.YELLOW], UsageRecordingEffect.new(func(u: Usage) -> void: checked[0] = u))
	var hand_actions: Array[Playable] = [action]
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"hand": hand_actions, "available": [ManaColor.YELLOW]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	assert_true(battle.can_play(PlayRequest.new(action.id, S.ids(battle, [ManaColor.YELLOW]))))

	var usage: Usage = checked[0]
	assert_not_null(usage)
	assert_eq(usage.user_side, Side.ENEMY)
	assert_same(usage.user, battle.enemy)
	assert_same(usage.opponent, battle.hero)
	assert_same(usage.used, action)
	assert_false(usage.used.is_upgraded)


func test_an_action_with_a_mismatching_payment_or_one_not_owned_cannot_be_used_and_state_is_unchanged() -> void:
	var battle: Battle = _create_enemy_turn([ManaColor.BLUE])
	var blue: Array[int] = S.ids(battle, [ManaColor.BLUE])
	var before: String = S.snapshot(battle)

	assert_false(battle.can_play(PlayRequest.new(red_damage6.id, blue)))
	assert_false(battle.play(PlayRequest.new(red_damage6.id, blue)).is_ok())
	assert_false(battle.can_play(PlayRequest.new("test_enemy.unknown", blue)))
	# 固有行動を持つ陣営のカードの個体IDや、何も指さない値では使えない。
	assert_false(battle.can_play(PlayRequest.new(S.red1_damage6.id, blue)))
	assert_false(battle.can_play(PlayRequest.new(null, blue)))
	assert_eq(S.snapshot(battle), before)


func test_a_side_with_a_hand_cannot_use_an_action_id() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED]})
	var battle: Battle = builder.build()

	assert_false(battle.can_play(PlayRequest.new(red_damage6.id, S.ids(battle, [ManaColor.RED]))))


func test_battle_cannot_start_if_two_actions_share_an_id() -> void:
	var duplicated: EnemyAction = EnemyAction.create(red_damage6.id, CardKind.DEFENSE, [CostSlot.BLUE], S.DamageAndBarrierEffect.new(0, 3))
	var actions: Array[Playable] = [red_damage6, duplicated]

	assert_null(Battle.start(S.setup(), CombatantSetup.new(S.HP, actions, S.STANDARD_BAG, 1, 0), S.ScriptedRandom.new()))
	assert_push_error_count(1)


func test_action_id_accepts_enemy_id_dot_action_name(value: String = use_parameters(["soot_blade_sentry.strike", "a.b", "enemy2.action_3"])) -> void:
	assert_true(EnemyActionId.is_valid(value))


func test_action_id_rejects_values_not_in_the_format(
		value: String = use_parameters(["strike", "soot_blade_sentry.", ".strike", "a.b.c", "Soot.strike", "soot__blade.strike", "soot.strike_", "soot.strike\n", ""])) -> void:
	assert_false(EnemyActionId.is_valid(value))


func test_an_action_needs_an_id_a_kind_and_an_effect() -> void:
	var effect := S.DamageAndBarrierEffect.new(1, 0)
	assert_null(EnemyAction.create("", CardKind.ATTACK, [CostSlot.RED], effect))
	assert_null(EnemyAction.create(red_damage6.id, 99, [CostSlot.RED], effect))
	assert_null(EnemyAction.create(red_damage6.id, CardKind.ATTACK, [CostSlot.RED], null))
	assert_push_error_count(3)


func test_an_actions_cost_cannot_be_changed_from_outside() -> void:
	assert_true(red_damage6.cost.is_read_only())
