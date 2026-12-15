extends GutTest
## 調律（レア。技・補助、黄1）：支払いに使わない未使用の実マナ1個を別の色（赤・青・黄）へ変え、続けて自分の袋から1個を即時に抽選して使えるマナに加える。
## 特殊強化（調律＋）は、追加抽選の前に赤・青・黄・白から引く色を指定する（袋にない色は選べず、選べる色がなければ通常の抽選）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

const R: int = ManaColor.RED
const B: int = ManaColor.BLUE
const Y: int = ManaColor.YELLOW
const W: int = ManaColor.WHITE


func _battle(card: CardInstance, available: Array, contents: Array[int], carried: Array[int] = []) -> Battle:
	return C.versus([card], available, {"bag_contents": contents, "carried": carried})


func _pay(battle: Battle) -> Array[int]:
	return S.ids(battle, [Y])


func _id_of(battle: Battle, color: int) -> int:
	return S.ids(battle, [color])[0]


func _play(battle: Battle, card: CardInstance, choice: Variant) -> PlayOutcome:
	return battle.play(PlayRequest.new(card.key, _pay(battle), choice))


func test_the_card_is_the_spec_support_card_costing_one_yellow() -> void:
	assert_eq(CardCatalog.tune.name, "調律")
	assert_eq(CardCatalog.tune.kind, CardKind.SUPPORT)
	assert_eq(CardCatalog.tune.style, CardStyle.TECHNIQUE)
	assert_eq(CardCatalog.tune.cost, [CostSlot.YELLOW] as Array[int])


func test_it_recolors_another_unused_mana_and_draws_one_into_the_usable_mana() -> void:
	var card := C.instance(1, CardCatalog.tune)
	var battle: Battle = _battle(card, [Y, R], [B, B, Y] as Array[int])
	var red: int = _id_of(battle, R)

	assert_true(_play(battle, card, {"mana": red, "color": Y}).is_ok())

	# 赤が黄に変わり、袋の先頭の青が使えるマナに加わる。袋は非復元で1個減る。
	assert_eq(S.colors_of(battle.hero.available_mana), [Y, B])
	assert_eq(battle.hero.available_mana[0].id, red)
	assert_eq(battle.hero.bag.remaining_count(), 2)
	assert_eq(battle.mana_events.map(func(e: ManaEvent) -> int: return e.kind), [ManaEvent.Kind.TUNED])


func test_the_target_must_be_a_mana_not_used_for_the_payment() -> void:
	var card := C.instance(1, CardCatalog.tune)
	var battle: Battle = _battle(card, [Y, R], [B] as Array[int])
	var yellow: int = _id_of(battle, Y)

	var prompts: Array[ChoicePrompt] = battle.choice_prompts(PlayRequest.new(card.key, _pay(battle)))

	assert_eq(prompts.size(), 1)
	assert_eq(prompts[0].kind, ChoicePromptKind.RETUNE_MANA)
	assert_true(prompts[0].chooses_color)
	assert_eq(prompts[0].options.map(func(m: Mana) -> int: return m.id), [_id_of(battle, R)])
	assert_false(_play(battle, card, {"mana": yellow, "color": R}).is_ok())


func test_it_needs_another_unused_mana_to_be_used_at_all() -> void:
	var card := C.instance(1, CardCatalog.tune)
	var battle: Battle = _battle(card, [Y], [B] as Array[int])

	assert_true(PaymentOptions.options_for(battle, card.key).is_empty())
	assert_false(battle.can_play(PlayRequest.new(card.key, _pay(battle), {"mana": 99, "color": R})))


func test_the_color_must_differ_from_the_current_one() -> void:
	var card := C.instance(1, CardCatalog.tune)
	var battle: Battle = _battle(card, [Y, R], [B] as Array[int])
	var red: int = _id_of(battle, R)

	assert_false(_play(battle, card, {"mana": red, "color": R}).is_ok())
	assert_false(_play(battle, card, {"mana": red, "color": W}).is_ok())
	assert_false(_play(battle, card, {"mana": red}).is_ok())
	assert_false(_play(battle, card, red).is_ok())
	assert_false(_play(battle, card, null).is_ok())
	assert_eq(S.colors_of(battle.hero.available_mana), [Y, R])
	assert_false(battle.hero.is_used(card.key))


func test_a_carried_mana_stays_carried_and_cannot_be_saved_again_after_the_change() -> void:
	var card := C.instance(1, CardCatalog.tune)
	var battle: Battle = _battle(card, [Y], [B] as Array[int], [R])
	var carried: Mana = battle.hero.available_mana[0]
	assert_true(carried.is_carried)

	assert_true(_play(battle, card, {"mana": carried.id, "color": B}).is_ok())

	var changed: Mana = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.id == carried.id)[0]
	assert_eq(changed.color, B)
	assert_true(changed.is_carried)
	assert_ne(battle.end_turn([changed.id] as Array[int]), "")


func test_a_changed_mana_keeps_its_enhancement_and_the_new_color_through_the_pool() -> void:
	var card := C.instance(1, CardCatalog.tune)
	var battle: Battle = _battle(card, [Y, BagToken.normal(R, ManaEnhancement.ATTACK)], [B] as Array[int])
	var red: int = _id_of(battle, R)

	assert_true(_play(battle, card, {"mana": red, "color": Y}).is_ok())
	assert_eq(battle.end_turn([red] as Array[int]), "")
	battle.end_turn([])

	# 保存したマナは、新しいIDではなく同じ個体のまま持ち越し分として使える（元のIDは変わらない）。
	var carried: Array = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.is_carried)
	assert_eq(carried.size(), 1)
	assert_eq(carried[0].color, Y)
	assert_eq(carried[0].enhancement, ManaEnhancement.ATTACK)


func test_a_white_can_be_changed_to_a_normal_color() -> void:
	var card := C.instance(1, CardCatalog.tune)
	var battle: Battle = _battle(card, [Y, W], [B] as Array[int])
	var white: int = _id_of(battle, W)

	assert_true(_play(battle, card, {"mana": white, "color": R}).is_ok())

	assert_eq(battle.hero.available_mana[0].color, R)


func test_the_extra_draw_that_is_a_bomb_explodes_and_adds_no_mana() -> void:
	var card := C.instance(1, CardCatalog.tune)
	var battle: Battle = _battle(card, [Y, R], [BagToken.bombed(B, false), B] as Array[int])

	assert_true(_play(battle, card, {"mana": _id_of(battle, R), "color": B}).is_ok())

	assert_eq(battle.hero.hp, S.HP - 5)
	assert_eq(battle.hero.available_mana.size(), 1)


func test_the_extra_draw_refills_an_empty_bag_first() -> void:
	var card := C.instance(1, CardCatalog.tune)
	var battle: Battle = C.versus([card], [Y, R], {"bag_contents": [] as Array[int], "bag_composition": [B, B] as Array[int]})

	assert_true(_play(battle, card, {"mana": _id_of(battle, R), "color": B}).is_ok())

	assert_eq(S.colors_of(battle.hero.available_mana), [B, B])
	assert_eq(battle.hero.bag.remaining_count(), 1)


# --- 特殊強化 ---

func test_the_upgraded_card_offers_the_colors_in_the_bag_for_the_draw_but_never_a_bomb() -> void:
	var card := C.instance(1, CardCatalog.tune, true)
	var contents: Array[int] = [R, BagToken.whitened(B), BagToken.bombed(Y, false)]
	var battle: Battle = _battle(card, [Y, R], contents)

	var prompt: ChoicePrompt = battle.choice_prompts(PlayRequest.new(card.key, _pay(battle)))[0]

	assert_eq(prompt.draw_colors, [R, W] as Array[int])
	var red: int = _id_of(battle, R)
	assert_false(_play(battle, card, {"mana": red, "color": B}).is_ok())
	assert_false(_play(battle, card, {"mana": red, "color": B, "draw": B}).is_ok())
	assert_false(_play(battle, card, {"mana": red, "color": B, "draw": ManaColor.BOMB}).is_ok())
	assert_true(battle.can_play(PlayRequest.new(card.key, _pay(battle), {"mana": red, "color": B, "draw": W})))


func test_the_upgraded_card_draws_the_chosen_color_even_if_it_is_not_at_the_front() -> void:
	var card := C.instance(1, CardCatalog.tune, true)
	var white: int = BagToken.whitened(B)
	var battle: Battle = _battle(card, [Y, R], [R, B, white, Y] as Array[int])

	assert_true(_play(battle, card, {"mana": _id_of(battle, R), "color": B, "draw": W}).is_ok())

	assert_eq(S.colors_of(battle.hero.available_mana), [B, W])
	assert_eq(battle.hero.bag.tokens(), [R, B, Y] as Array[int])


func test_the_upgraded_card_with_nothing_to_choose_draws_normally() -> void:
	var card := C.instance(1, CardCatalog.tune, true)
	var battle: Battle = _battle(card, [Y, R], [BagToken.bombed(Y, false)] as Array[int])

	var prompt: ChoicePrompt = battle.choice_prompts(PlayRequest.new(card.key, _pay(battle)))[0]

	assert_true(prompt.draw_colors.is_empty())
	assert_true(_play(battle, card, {"mana": _id_of(battle, R), "color": B}).is_ok())
	assert_eq(battle.hero.hp, S.HP - 5)


func test_the_normal_card_does_not_ask_for_a_draw_color() -> void:
	var card := C.instance(1, CardCatalog.tune)
	var battle: Battle = _battle(card, [Y, R], [R, B] as Array[int])

	var prompt: ChoicePrompt = battle.choice_prompts(PlayRequest.new(card.key, _pay(battle)))[0]

	assert_true(prompt.draw_colors.is_empty())
	assert_false(_play(battle, card, {"mana": _id_of(battle, R), "color": B, "draw": B}).is_ok())
