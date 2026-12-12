extends GutTest
## 合法な支払い候補の列挙（合法な実マナのみ候補、実質1通りなら自動選択の土台）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const P = preload("res://test/unit/core/combat/pending_effect_test_support.gd")

var red := ManaKind.new(ManaColor.RED, false)
var carried_red := ManaKind.new(ManaColor.RED, true)
var blue := ManaKind.new(ManaColor.BLUE, false)
var yellow := ManaKind.new(ManaColor.YELLOW, false)


func _hero_turn(available: Array, carried: Array = [], used: Array = [], pending: Array = []) -> Battle:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": available, "carried": carried, "used": used, "pending_effects": pending})
	return builder.build()


func _kinds_text(options: Array[PaymentOption]) -> Array:
	return options.map(func(o: PaymentOption) -> String: return str(o.kinds))


func test_same_kind_mana_are_merged_into_one_payment_and_the_earlier_individual_is_used() -> void:
	var battle: Battle = _hero_turn([ManaColor.BLUE, ManaColor.RED, ManaColor.RED])

	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, S.red1_damage6.id)

	assert_eq(options.size(), 1)
	assert_eq(str(options[0].kinds), str([red]))
	assert_eq(options[0].payment, [battle.hero.available_mana[1].id] as Array[int])


func test_carried_and_this_turns_draw_are_listed_as_different_kinds() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED], [ManaColor.RED])

	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, S.red1_damage6.id)

	assert_eq(_kinds_text(options), [str([carried_red]), str([red])])
	assert_eq(options[0].payment, [battle.hero.available_mana[0].id] as Array[int])
	assert_eq(options[1].payment, [battle.hero.available_mana[1].id] as Array[int])


func test_swapping_slots_with_the_same_print_is_the_same_payment() -> void:
	# 赤2のカードに、持ち越しの赤1個と当ターン抽選の赤2個。（持越・抽選）と（抽選・持越）は同じ、（抽選・抽選）は別。
	var battle: Battle = _hero_turn([ManaColor.RED, ManaColor.RED], [ManaColor.RED])

	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, S.red2_damage14.id)

	assert_eq(_kinds_text(options), [str([carried_red, red]), str([red, red])])
	var ids: Array = S.ids_of(battle.hero.available_mana)
	assert_eq(options[0].payment, [ids[0], ids[1]] as Array[int])
	assert_eq(options[1].payment, [ids[1], ids[2]] as Array[int])


func test_slots_with_different_prints_are_distinguished_by_the_kinds_per_slot() -> void:
	# 黄＋任意に、黄2個と赤1個。任意枠を黄で払うか赤で払うかは別の支払い。
	var battle: Battle = _hero_turn([ManaColor.YELLOW, ManaColor.RED, ManaColor.YELLOW])

	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, S.yellow_any_no_effect.id)

	assert_eq(_kinds_text(options), [str([yellow, red]), str([yellow, yellow])])
	var ids: Array = S.ids_of(battle.hero.available_mana)
	assert_eq(options[0].payment, [ids[0], ids[1]] as Array[int])
	assert_eq(options[1].payment, [ids[0], ids[2]] as Array[int])


func test_every_listed_payment_is_legal_and_state_and_random_are_unchanged() -> void:
	var random := S.ScriptedRandom.new()
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.YELLOW, ManaColor.RED, ManaColor.BLUE], "carried": [ManaColor.YELLOW]})
	builder.random = random
	var battle: Battle = builder.build()
	var before: String = S.snapshot(battle)

	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, S.yellow_any_no_effect.id)

	assert_false(options.is_empty())
	for option in options:
		assert_true(battle.can_play(PlayRequest.new(S.yellow_any_no_effect.id, option.payment)))
	assert_eq(S.snapshot(battle), before)
	assert_eq(random.calls, 0)


func test_empty_if_the_colors_do_not_suffice() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED, ManaColor.BLUE])

	assert_true(PaymentOptions.options_for(battle, S.red2_damage14.id).is_empty())


func test_empty_for_a_used_card() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED], [], [S.red1_damage6.id])

	assert_true(PaymentOptions.options_for(battle, S.red1_damage6.id).is_empty())


func test_empty_for_a_pending_effect_only_card_while_the_same_named_pending_effect_remains() -> void:
	# 共通の判定（同名の待機効果）で使えないものは、合法性の判定1か所に任せて候補から外れる。
	var cost: Array[int] = [CostSlot.YELLOW]
	var source := CardInstance.new(10, CardDefinition.create("test_yellow1_pending_only", "黄1・待機効果だけ", CardKind.SUPPORT, CardStyle.COMMON, cost,
		P.PendingSourceEffect.new("test_pending", 0, func() -> PendingEffect: return P.TestPending.new("test_pending"))), false)
	var hand_cards: Array[Playable] = [S.red1_damage6, S.red2_damage14, S.blue1_barrier6, S.yellow_any_no_effect, source]
	var pending: Array[PendingEffect] = [P.TestPending.new("test_pending")]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hand": hand_cards, "available": [ManaColor.YELLOW], "pending_effects": pending})
	var battle: Battle = builder.build()

	assert_true(PaymentOptions.options_for(battle, source.id).is_empty())


func test_empty_for_something_the_active_side_cannot_use() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED])

	assert_true(PaymentOptions.options_for(battle, "test_enemy.none").is_empty())


func test_empty_after_the_decision() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED, ManaColor.RED]})
	builder.enemy = Builder.CombatantState.new({"hp": 6})
	var battle: Battle = builder.build()
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_true(battle.is_over())
	assert_true(PaymentOptions.options_for(battle, S.red2_damage14.id).is_empty())


func test_on_the_enemys_turn_the_payments_of_the_enemys_action_are_listed() -> void:
	var action: EnemyAction = EnemyAction.create("test_enemy.blue_barrier3", CardKind.DEFENSE, [CostSlot.BLUE], S.DamageAndBarrierEffect.new(0, 3))
	var actions: Array[Playable] = [action]
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"hand": actions, "draw_count": 2, "max_pool_size": 0, "available": [ManaColor.BLUE, ManaColor.BLUE]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, action.id)

	assert_eq(options.size(), 1)
	assert_eq(str(options[0].kinds), str([blue]))
	assert_eq(options[0].payment, [battle.enemy.available_mana[0].id] as Array[int])


func test_something_without_cost_has_one_empty_payment() -> void:
	var action: EnemyAction = EnemyAction.create("test_enemy.free", CardKind.SUPPORT, [], S.DamageAndBarrierEffect.new(0, 1))
	var actions: Array[Playable] = [action]
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"hand": actions, "draw_count": 1, "max_pool_size": 0})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, action.id)

	assert_eq(options.size(), 1)
	assert_true(options[0].kinds.is_empty())
	assert_true(options[0].payment.is_empty())
