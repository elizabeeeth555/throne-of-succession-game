extends GutTest
## 戦闘開始時の特性のフック（CombatantTrait.on_battle_start）、失効しない待機効果（PendingEffectExpiry.NEVER）、
## 待機効果のフックからの操作（バリアの再設定・自傷・別の待機効果の付け替え）と、無効化の判定へ渡す本体の使用。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const P = preload("res://test/unit/core/combat/pending_effect_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


class StartTrait extends CombatantTrait:
	var calls: Array[int] = []

	func on_battle_start(context: TraitContext) -> void:
		calls.append(context.actor)
		context.set_barrier(7)
		context.add_pending_effect(ForeverPending.new())


class ForeverPending extends PendingEffect:
	func key() -> String:
		return "forever"

	func expiry() -> int:
		return PendingEffectExpiry.NEVER


func _setup(traits: Array[CombatantTrait]) -> CombatantSetup:
	return CombatantSetup.new(30, S.hand(), S.STANDARD_BAG, S.DRAW_COUNT, S.MAX_POOL_SIZE, traits)


func test_battle_start_calls_the_traits_of_both_sides_before_the_first_turn() -> void:
	var hero_trait := StartTrait.new()
	var enemy_trait := StartTrait.new()

	var battle := Battle.start(_setup([hero_trait] as Array[CombatantTrait]), _setup([enemy_trait] as Array[CombatantTrait]), S.ScriptedRandom.new())

	assert_eq(hero_trait.calls, [Side.HERO])
	assert_eq(enemy_trait.calls, [Side.ENEMY])
	assert_eq(battle.enemy.barrier, 7)
	# 英雄の最初の自ターン開始でバリアは戻る（自ターン開始の処理より前に呼んでいる）。
	assert_eq(battle.hero.barrier, 0)
	assert_eq(battle.enemy.pending_effects.size(), 1)


func test_a_battle_built_from_a_state_does_not_call_the_start_hook() -> void:
	var trait_instance := StartTrait.new()
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"traits": [trait_instance]})

	builder.build()

	assert_eq(trait_instance.calls.size(), 0)


func test_a_pending_effect_that_never_expires_stays_through_the_turns() -> void:
	var battle := Battle.start(S.setup(), _setup([StartTrait.new()] as Array[CombatantTrait]), S.ScriptedRandom.new())

	for i in 4:
		battle.end_turn([])

	assert_eq(battle.enemy.pending_effects.size(), 1)
	assert_true(battle.enemy.has_pending_effect("forever"))


class HookEffect extends PendingEffect:
	var kind: String

	func _init(p_kind: String = "") -> void:
		kind = p_kind

	func key() -> String:
		return "hook_" + kind

	func expiry() -> int:
		return PendingEffectExpiry.NEVER

	func on_owner_turn_started(effect_context: PendingEffectContext) -> void:
		match kind:
			"barrier":
				effect_context.set_barrier(12)
			"lose_hp":
				effect_context.lose_hp(5)
			"replace_other":
				var other: PendingEffect = effect_context.find_pending_effect("hook_other")
				effect_context.replace_other(other, HookEffect.new("replaced"))


func test_a_pending_effect_hook_can_reset_the_barrier_and_lose_hp_ignoring_barrier() -> void:
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"barrier": 9, "pending_effects": [HookEffect.new("barrier")]})
	var battle: Battle = builder.build()

	# 英雄の自ターンを終えると、敵の自ターン開始でバリアが0に戻ってから12に再設定される。
	battle.end_turn([])

	assert_eq(battle.enemy.barrier, 12)

	var builder2 := Builder.new()
	builder2.enemy = Builder.CombatantState.new({"barrier": 9, "pending_effects": [HookEffect.new("lose_hp")]})
	var battle2: Battle = builder2.build()
	battle2.end_turn([])

	assert_eq(battle2.enemy.hp, 35)
	assert_eq(battle2.enemy.barrier, 0)


func test_a_pending_effect_hook_can_replace_another_pending_effect() -> void:
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"pending_effects": [HookEffect.new("replace_other"), HookEffect.new("other")]})
	var battle: Battle = builder.build()

	battle.end_turn([])

	assert_false(battle.enemy.has_pending_effect("hook_other"))
	assert_true(battle.enemy.has_pending_effect("hook_replaced"))


class BodyCheckPending extends PendingEffect:
	var seen: Array = []

	func key() -> String:
		return "body_check"

	func nullifies_damage(_context: DamageContext, body: Usage = null) -> bool:
		seen.append(body)
		return false


func test_the_nullify_check_receives_the_body_usage_of_a_card_and_null_for_damage_without_a_body() -> void:
	var check := BodyCheckPending.new()
	var created: Dictionary = S.create_with_effect(S.ActionEffect.new(func(context: EffectContext) -> void:
		context.deal_damage(3, DamageOrigin.DIRECT, DamageMitigation.NORMAL)),
		Builder.CombatantState.new({"pending_effects": [check]}))
	var battle: Battle = created["battle"]

	S.play_scripted(battle, created["card"])
	battle.apply_damage(Side.ENEMY, 2, DamageContext.create(Side.HERO, null, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL))

	assert_eq(check.seen.size(), 2)
	assert_true(check.seen[0] is Usage)
	assert_null(check.seen[1])
