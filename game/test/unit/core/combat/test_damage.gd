extends GutTest
## ダメージの2軸（発生源・軽減）・貫通・結果。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


## 敵のHP・バリアを決めて、英雄が1回だけダメージを与え、その結果を返す。{battle, result}
func _deal(enemy_hp: int, enemy_barrier: int, amount: int, mitigation: int, piercing: int = 0, origin: int = DamageOrigin.DIRECT) -> Dictionary:
	var holder: Array = [DamageResult.new()]
	var created: Dictionary = S.create_with_effect(
		S.ActionEffect.new(func(context: EffectContext) -> void:
			holder[0] = context.deal_damage(amount, origin, mitigation, piercing)),
		Builder.CombatantState.new({"hp": enemy_hp, "barrier": enemy_barrier}))
	S.play_scripted(created["battle"], created["card"])
	return {"battle": created["battle"], "result": holder[0]}


func _assert_result(result: DamageResult, barrier_damage: int, hp_damage: int) -> void:
	assert_true(result.equals(DamageResult.new(barrier_damage, hp_damage, 0)), "結果が違う：%s（期待 %d, %d, 0）" % [str(result), barrier_damage, hp_damage])


func test_normal_damage_is_absorbed_by_barrier_first_then_hits_hp() -> void:
	var d: Dictionary = _deal(S.HP, 6, 10, DamageMitigation.NORMAL)
	var battle: Battle = d["battle"]

	_assert_result(d["result"], 6, 4)
	assert_eq(battle.enemy.barrier, 0)
	assert_eq(battle.enemy.hp, S.HP - 4)


func test_barrier_ignoring_damage_leaves_barrier_and_hits_hp_fully() -> void:
	var d: Dictionary = _deal(S.HP, 6, 10, DamageMitigation.IGNORE_BARRIER)
	var battle: Battle = d["battle"]

	_assert_result(d["result"], 0, 10)
	assert_eq(battle.enemy.barrier, 6)
	assert_eq(battle.enemy.hp, S.HP - 10)


# 貫通量はバリアに吸収させない最大量。ダメージの総量は増やさない。
func test_only_the_piercing_amount_passes_barrier_to_hp(
		params = use_parameters([[8, 5, 3, 5], [3, 5, 0, 3], [8, 8, 0, 8], [8, 0, 8, 0]])) -> void:
	# [総量, 貫通, 期待するバリアの削り, 期待するHPの削り]
	var d: Dictionary = _deal(S.HP, 10, params[0], DamageMitigation.NORMAL, params[1])
	var battle: Battle = d["battle"]

	_assert_result(d["result"], params[2], params[3])
	assert_eq(battle.enemy.barrier, 10 - params[2])
	assert_eq(battle.enemy.hp, S.HP - params[3])


func test_remaining_barrier_absorbs_the_non_piercing_part_and_rest_plus_piercing_hit_hp() -> void:
	# 8ダメージ・貫通3・バリア2：貫通しない5のうち2をバリアが吸収し、残り3と貫通分3がHPへ。
	var d: Dictionary = _deal(S.HP, 2, 8, DamageMitigation.NORMAL, 3)
	var battle: Battle = d["battle"]

	_assert_result(d["result"], 2, 6)
	assert_eq(battle.enemy.barrier, 0)
	assert_eq(battle.enemy.hp, S.HP - 6)


func test_normal_damage_equal_to_barrier_zeroes_the_barrier_without_hurting_hp() -> void:
	var d: Dictionary = _deal(1, 6, 6, DamageMitigation.NORMAL)
	var battle: Battle = d["battle"]

	_assert_result(d["result"], 6, 0)
	assert_eq(battle.enemy.barrier, 0)
	assert_eq(battle.enemy.hp, 1)
	assert_false(battle.is_over())


func test_battle_ends_when_the_part_beyond_barrier_brings_hp_exactly_to_zero() -> void:
	var d: Dictionary = _deal(4, 6, 10, DamageMitigation.NORMAL)
	var battle: Battle = d["battle"]

	_assert_result(d["result"], 6, 4)
	assert_eq(battle.enemy.hp, 0)
	assert_eq(battle.winner, Side.HERO)


func test_hp_damage_counts_only_up_to_remaining_hp() -> void:
	var d: Dictionary = _deal(3, 0, 10, DamageMitigation.IGNORE_BARRIER)
	var battle: Battle = d["battle"]

	assert_eq(d["result"].hp_damage, 3)
	assert_eq(battle.enemy.hp, 0)


# 発生源の軸と軽減の軸は別々で、独立した発生源のダメージも通常ならバリアで軽減される。
func test_origin_axis_does_not_change_mitigation(origin: int = use_parameters([DamageOrigin.DIRECT, DamageOrigin.INDEPENDENT])) -> void:
	var d: Dictionary = _deal(S.HP, 6, 10, DamageMitigation.NORMAL, 0, origin)

	_assert_result(d["result"], 6, 4)


# 計算済みの結果を反映する側でも、今のバリア・HPを超えて削れないことを保証する。
func test_combatant_cannot_apply_a_result_beyond_current_barrier_and_hp(params = use_parameters([[4, 0], [0, 6], [-1, 0], [0, -1]])) -> void:
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"hp": 5, "barrier": 3})
	var target: Combatant = builder.build().enemy

	target.apply_damage(DamageResult.new(params[0], params[1], 0))

	assert_push_error_count(1)
	assert_eq([target.hp, target.barrier], [5, 3])


func test_combatant_can_apply_a_result_up_to_exactly_current_barrier_and_hp() -> void:
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"hp": 5, "barrier": 3})
	var target: Combatant = builder.build().enemy

	target.apply_damage(DamageResult.new(3, 5, 0))

	assert_eq([target.hp, target.barrier], [0, 0])


func test_context_has_source_side_card_and_its_kind() -> void:
	var card := CardInstance.new(1, S.blue1_barrier6_definition, false)
	var context: DamageContext = DamageContext.create(Side.ENEMY, card, DamageOrigin.INDEPENDENT, DamageMitigation.IGNORE_BARRIER, 0)

	assert_eq(context.source, Side.ENEMY)
	assert_same(context.source_playable, card)
	assert_eq(context.card_kind(), CardKind.DEFENSE)
	assert_false(context.is_direct())
	assert_eq(context.mitigation, DamageMitigation.IGNORE_BARRIER)


func test_context_without_a_card_has_no_card_kind() -> void:
	var context: DamageContext = DamageContext.create(Side.HERO, null, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL, 0)

	assert_null(context.card_kind())


func test_piercing_cannot_be_negative() -> void:
	assert_null(DamageContext.create(Side.HERO, null, DamageOrigin.DIRECT, DamageMitigation.NORMAL, -1))
	assert_push_error_count(1)


func test_barrier_ignoring_damage_cannot_specify_piercing() -> void:
	assert_null(DamageContext.create(Side.HERO, null, DamageOrigin.DIRECT, DamageMitigation.IGNORE_BARRIER, 1))
	assert_push_error_count(1)


func test_out_of_range_axis_values_cannot_be_specified() -> void:
	assert_null(DamageContext.create(Side.HERO, null, 99, DamageMitigation.NORMAL, 0))
	assert_null(DamageContext.create(Side.HERO, null, DamageOrigin.DIRECT, 99, 0))
	assert_null(DamageContext.create(99, null, DamageOrigin.DIRECT, DamageMitigation.NORMAL, 0))
	assert_push_error_count(3)


# 直接攻撃は、カード本体・固有行動の本体からの直接ダメージ。種類（攻撃／防御／補助）には関わらず、種類は文脈の card_kind で別に見る。
func test_direct_damage_from_a_card_or_action_body_is_a_direct_attack(kind: int = use_parameters([CardKind.ATTACK, CardKind.SUPPORT])) -> void:
	var definition: CardDefinition = CardDefinition.create("test_direct_attack", "直接攻撃", kind, CardStyle.COMMON, [CostSlot.RED], S.DamageAndBarrierEffect.new(1, 0))
	var card := CardInstance.new(1, definition, false)
	var action: EnemyAction = EnemyAction.create("test_enemy.direct_attack", kind, [CostSlot.RED], S.DamageAndBarrierEffect.new(1, 0))

	assert_true(DamageContext.create(Side.HERO, card, DamageOrigin.DIRECT, DamageMitigation.NORMAL, 0).is_direct_attack())
	assert_true(DamageContext.create(Side.ENEMY, action, DamageOrigin.DIRECT, DamageMitigation.NORMAL, 0).is_direct_attack())


func test_independent_damage_and_direct_damage_without_a_playable_are_not_direct_attacks() -> void:
	var card := CardInstance.new(1, S.red1_damage6_definition, false)
	var independent: DamageContext = DamageContext.create(Side.HERO, card, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL, 0)
	var without_playable: DamageContext = DamageContext.create(Side.HERO, null, DamageOrigin.DIRECT, DamageMitigation.NORMAL, 0)

	assert_false(independent.is_direct_attack())
	assert_true(without_playable.is_direct())
	assert_false(without_playable.is_direct_attack())
