extends GutTest
## 基本補助（次カードの正のダメージ／バリア+2→+3。次自ターン開始まで、次のカード1枚で消費）と同名の待機効果。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


func test_it_adds_to_the_positive_damage_of_the_next_card() -> void:
	for case in [[false, 2], [true, 3]]:
		var support := C.instance(1, CardCatalog.basic_support, case[0])
		var attack := C.instance(2, CardCatalog.basic_attack)
		var battle: Battle = C.hero_turn([support, attack], [ManaColor.YELLOW, ManaColor.RED])

		C.play(battle, support, [ManaColor.YELLOW])
		C.play(battle, attack, [ManaColor.RED])

		assert_eq(battle.enemy.hp, S.HP - (4 + case[1]), str(case))


func test_it_adds_to_the_positive_barrier_of_the_next_card() -> void:
	var support := C.instance(1, CardCatalog.basic_support)
	var defense := C.instance(2, CardCatalog.basic_defense)
	var battle: Battle = C.hero_turn([support, defense], [ManaColor.YELLOW, ManaColor.BLUE])

	C.play(battle, support, [ManaColor.YELLOW])
	C.play(battle, defense, [ManaColor.BLUE])

	assert_eq(battle.hero.barrier, 3 + 2)


func test_when_the_next_card_gives_both_damage_and_barrier_it_adds_to_both() -> void:
	var support := C.instance(1, CardCatalog.basic_support)
	var branch := C.instance(2, CardCatalog.branch_art)
	var battle: Battle = C.hero_turn([support, branch], [ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW])

	C.play(battle, support, [ManaColor.YELLOW])
	C.play(battle, branch, [ManaColor.YELLOW, ManaColor.YELLOW])

	# 分岐術の黄：4ダメージ＋バリア3。
	assert_eq(battle.enemy.hp, S.HP - (4 + 2))
	assert_eq(battle.hero.barrier, 3 + 2)


func test_it_is_consumed_by_one_card_and_does_not_add_to_the_second_card() -> void:
	var support := C.instance(1, CardCatalog.basic_support)
	var first := C.instance(2, CardCatalog.basic_attack)
	var second := C.instance(3, CardCatalog.basic_attack)
	var battle: Battle = C.hero_turn([support, first, second], [ManaColor.YELLOW, ManaColor.RED, ManaColor.RED])

	C.play(battle, support, [ManaColor.YELLOW])
	assert_eq(battle.hero.pending_effects.size(), 1)
	C.play(battle, first, [ManaColor.RED])
	assert_eq(battle.hero.pending_effects.size(), 0)
	C.play(battle, second, [ManaColor.RED])

	assert_eq(battle.enemy.hp, S.HP - 6 - 4)


func test_it_is_consumed_by_the_next_card_even_if_that_card_has_no_positive_value() -> void:
	var support := C.instance(1, CardCatalog.basic_support)
	var no_effect: CardInstance = S.yellow_any_no_effect
	var attack := C.instance(2, CardCatalog.basic_attack)
	var hand: Array[Playable] = [support, no_effect, attack, C.instance(101, CardCatalog.slash), C.instance(102, CardCatalog.slash)]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hand": hand, "available": [ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.BLUE], "carried": [ManaColor.RED]})
	var battle: Battle = builder.build()

	C.play(battle, support, [ManaColor.YELLOW])
	C.play(battle, no_effect, [ManaColor.YELLOW, ManaColor.BLUE])
	assert_eq(battle.hero.pending_effects.size(), 0)
	C.play(battle, attack, [ManaColor.RED])

	assert_eq(battle.enemy.hp, S.HP - 4)


func test_if_unused_it_expires_at_the_owners_next_turn_start_and_does_not_add_to_the_opponents_damage() -> void:
	var support := C.instance(1, CardCatalog.basic_support)
	var strike := EnemyAction.create("test_enemy.strike", CardKind.ATTACK, [CostSlot.ANY] as Array[int], FixedEffect.create(Upgradable.new(6, 6)))
	var battle: Battle = C.hero_turn([support], [ManaColor.YELLOW], [strike])

	C.play(battle, support, [ManaColor.YELLOW])
	battle.end_turn([])

	# 相手ターン：残っているが、相手の出すダメージは修正しない。
	assert_eq(battle.hero.pending_effects.size(), 1)
	battle.play(PlayRequest.new(strike.key, [battle.enemy.available_mana[0].id] as Array[int]))
	assert_eq(battle.hero.hp, S.HP - 6)

	battle.end_turn([])
	assert_eq(battle.hero.pending_effects.size(), 0)


func test_a_second_basic_support_cannot_be_used_while_one_remains_and_can_after_it_is_consumed() -> void:
	var first := C.instance(1, CardCatalog.basic_support)
	var second := C.instance(2, CardCatalog.basic_support)
	var attack := C.instance(3, CardCatalog.basic_attack)
	var battle: Battle = C.hero_turn([first, second, attack], [ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.RED])

	C.play(battle, first, [ManaColor.YELLOW])
	assert_false(C.can_play(battle, second, [ManaColor.YELLOW]))
	assert_false(C.play(battle, second, [ManaColor.YELLOW]).is_ok())

	C.play(battle, attack, [ManaColor.RED])
	assert_true(C.can_play(battle, second, [ManaColor.YELLOW]))


func test_it_is_declared_as_a_pending_effect_only_card_without_an_immediate_effect() -> void:
	var effect: CardEffect = CardCatalog.basic_support.effect

	assert_true(effect.declares_pending_effect())
	assert_eq(effect.pending_effect_key(), "basic_support")
	assert_false(effect.has_immediate_effect())


func test_a_negative_bonus_is_refused() -> void:
	assert_null(BasicSupportEffect.create(Upgradable.new(-1, 3)))
	assert_push_error_count(1)
