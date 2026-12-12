extends GutTest
## 解決順の段と、決着の打ち切り・相打ち。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


func _record_stages(battle: Battle) -> Array[int]:
	var stages: Array[int] = []
	battle.stage_starting.connect(func(stage: int) -> void: stages.append(stage))
	return stages


func test_without_a_decision_stages_run_from_payment_to_inscriptions_in_order() -> void:
	var created: Dictionary = S.create_with_effect(S.ActionEffect.new(func(context: EffectContext) -> void:
		context.deal_damage(1, DamageOrigin.DIRECT, DamageMitigation.NORMAL)))
	var stages: Array[int] = _record_stages(created["battle"])

	S.play_scripted(created["battle"], created["card"])

	assert_eq(stages, [
		ResolutionStage.PAYMENT,
		ResolutionStage.CARD_BODY,
		ResolutionStage.ENHANCED_MANA,
		ResolutionStage.AFTER_PLAY_TRIGGERS,
		ResolutionStage.INSCRIPTIONS,
	])


func test_later_stages_do_not_run_if_the_card_body_decides_the_battle() -> void:
	var created: Dictionary = S.create_with_effect(S.ActionEffect.new(func(context: EffectContext) -> void:
		context.deal_damage(S.HP, DamageOrigin.DIRECT, DamageMitigation.NORMAL)))
	var battle: Battle = created["battle"]
	var stages: Array[int] = _record_stages(battle)

	S.play_scripted(battle, created["card"])

	assert_eq(battle.winner, Side.HERO)
	assert_eq(stages, [ResolutionStage.PAYMENT, ResolutionStage.CARD_BODY])


func test_winner_is_checked_every_time_damage_is_applied() -> void:
	var holder: Array = [null]
	var winners: Array = []
	var created: Dictionary = S.create_with_effect(S.ActionEffect.new(func(context: EffectContext) -> void:
		context.deal_damage(S.HP - 1, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
		winners.append(holder[0].winner)
		context.deal_damage(1, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
		winners.append(holder[0].winner)))
	holder[0] = created["battle"]

	S.play_scripted(created["battle"], created["card"])

	assert_eq(winners, [null, Side.HERO])


func test_effect_operations_after_the_decision_do_not_change_state() -> void:
	var results: Array = []
	var created: Dictionary = S.create_with_effect(
		S.ActionEffect.new(func(context: EffectContext) -> void:
			results.append(context.deal_damage(10, DamageOrigin.DIRECT, DamageMitigation.NORMAL))
			results.append(context.deal_damage(5, DamageOrigin.DIRECT, DamageMitigation.IGNORE_BARRIER))
			context.gain_barrier(5)),
		Builder.CombatantState.new({"hp": 10, "barrier": 0}))
	var battle: Battle = created["battle"]

	S.play_scripted(battle, created["card"])

	assert_eq(battle.winner, Side.HERO)
	assert_eq(results.size(), 2)
	assert_true(results[0].equals(DamageResult.new(0, 10, 0)))
	assert_true(results[1].equals(DamageResult.new()))
	assert_eq(battle.hero.barrier, 0)


func test_damage_that_did_not_decide_notifies_context_result_and_target() -> void:
	var holder: Array = [DamageResult.new()]
	var created: Dictionary = S.create_with_effect(
		S.ActionEffect.new(func(context: EffectContext) -> void:
			holder[0] = context.deal_damage(8, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL, 3)),
		Builder.CombatantState.new({"barrier": 2}))
	var battle: Battle = created["battle"]
	var card: CardInstance = created["card"]
	var notified: Array = []
	battle.damage_taken.connect(func(context: DamageContext, result: DamageResult, target: int) -> void:
		notified.append([context, result, target, battle.get_combatant(target).hp]))

	S.play_scripted(battle, card)

	assert_eq(notified.size(), 1)
	var context: DamageContext = notified[0][0]
	assert_eq(context.source, Side.HERO)
	assert_same(context.source_playable, card)
	assert_eq(context.origin, DamageOrigin.INDEPENDENT)
	assert_eq(context.mitigation, DamageMitigation.NORMAL)
	assert_eq(context.piercing, 3)
	assert_true(notified[0][1].equals(holder[0]))
	assert_eq(notified[0][2], Side.ENEMY)
	assert_eq(notified[0][3], S.HP - holder[0].hp_damage) # 適用した後に通知する


# 勝敗が確定したら以降の処理をしない。とどめのダメージに反応させると、反撃で勝者が変わりうる。
func test_damage_that_decided_the_battle_is_not_notified() -> void:
	var created: Dictionary = S.create_with_effect(S.ActionEffect.new(func(context: EffectContext) -> void:
		context.deal_damage(S.HP - 1, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
		context.deal_damage(1, DamageOrigin.DIRECT, DamageMitigation.NORMAL)))
	var battle: Battle = created["battle"]
	var notified: Array = []
	battle.damage_taken.connect(func(_context: DamageContext, result: DamageResult, _target: int) -> void: notified.append(result))

	S.play_scripted(battle, created["card"])

	assert_eq(battle.winner, Side.HERO)
	assert_eq(notified.size(), 1)
	assert_true(notified[0].equals(DamageResult.new(0, S.HP - 1, 0)))


# 1件のダメージ適用で両陣営のHPが0になる仕組みはまだないので、判定そのものを確かめる。
func test_hero_loses_when_hero_hp_is_zero_regardless_of_enemy_hp(params = use_parameters([[0, 0, Side.ENEMY], [0, 5, Side.ENEMY], [5, 0, Side.HERO]])) -> void:
	# 相打ちは英雄の敗北。
	assert_eq(Battle.decide_winner(params[0], params[1]), params[2])


func test_no_decision_while_both_sides_have_hp() -> void:
	assert_null(Battle.decide_winner(1, 1))
