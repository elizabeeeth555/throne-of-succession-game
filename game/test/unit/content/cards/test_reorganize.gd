extends GutTest
## 再編（技・補助、黄1）：自分の現在の袋から異なる個体を2個（強化後3個）ランダムに提示し、1個を赤・青・黄の1色へ変える。
## 同じ個体の位置を保ち、補充用構成の対応する1個（と予約袋の対応する個体）も更新する。戦闘限り。キャンセルは何も消費しない。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

const R: int = ManaColor.RED
const B: int = ManaColor.BLUE
const Y: int = ManaColor.YELLOW
const W: int = ManaColor.WHITE


func _battle(card: CardInstance, contents: Array[int], composition: Array[int] = [], seed_value: int = 7) -> Battle:
	var overrides: Dictionary = {"bag_contents": contents}
	if not composition.is_empty():
		overrides["bag_composition"] = composition
	return C.hero_turn([card], [Y], [], S.HP, DeterministicRandom.from_seed(seed_value), overrides)


func _request(battle: Battle, card: CardInstance, choice: Variant = null) -> PlayRequest:
	return PlayRequest.new(card.key, S.ids(battle, [Y]), choice)


func _choice(position: int, color: int) -> Dictionary:
	return {"mana": position, "color": color}


func test_the_card_is_the_spec_support_card_costing_one_yellow() -> void:
	assert_eq(CardCatalog.reorganize.name, "再編")
	assert_eq(CardCatalog.reorganize.kind, CardKind.SUPPORT)
	assert_eq(CardCatalog.reorganize.style, CardStyle.TECHNIQUE)
	assert_eq(CardCatalog.reorganize.cost, [CostSlot.YELLOW] as Array[int])


func test_it_offers_two_distinct_individuals_and_three_when_upgraded() -> void:
	for case in [[false, 2], [true, 3]]:
		var card := C.instance(1, CardCatalog.reorganize, case[0])
		var battle: Battle = _battle(card, [R, B, Y, R, B] as Array[int])

		var candidates: Array = battle.preview_candidates(_request(battle, card))

		assert_eq(candidates.size(), case[1])
		var distinct: Dictionary = {}
		for position: int in candidates:
			assert_true(position >= 0 and position < 5)
			distinct[position] = true
		assert_eq(distinct.size(), case[1])


func test_a_bag_smaller_than_the_candidate_count_offers_what_it_has() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var battle: Battle = _battle(card, [R] as Array[int])

	assert_eq(battle.preview_candidates(_request(battle, card)).size(), 1)


func test_previewing_twice_gives_the_same_candidates_and_changes_nothing() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var battle: Battle = _battle(card, [R, B, Y, R, B] as Array[int])
	var before: String = S.snapshot(battle)

	var first: Array = battle.preview_candidates(_request(battle, card))
	var second: Array = battle.preview_candidates(_request(battle, card))

	assert_eq(first, second)
	assert_eq(S.snapshot(battle), before)
	assert_eq(battle.hero.bag.tokens(), [R, B, Y, R, B] as Array[int])


func test_the_prompt_shows_the_candidates_with_their_token_faces_and_asks_for_a_color() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var contents: Array[int] = [R, BagToken.whitened(B), BagToken.bombed(Y, false), BagToken.normal(R, ManaEnhancement.ATTACK)]
	var battle: Battle = _battle(card, contents)

	var prompts: Array[ChoicePrompt] = battle.choice_prompts(_request(battle, card))

	assert_eq(prompts.size(), 1)
	assert_eq(prompts[0].kind, ChoicePromptKind.REORGANIZE_BAG_MANA)
	assert_true(prompts[0].chooses_color)
	var candidates: Array = battle.preview_candidates(_request(battle, card))
	assert_eq(prompts[0].options.map(func(m: Mana) -> int: return m.id), candidates)
	for mana in prompts[0].options:
		assert_eq(mana.color, BagToken.face(contents[mana.id]))
		assert_eq(mana.enhancement, BagToken.enhancement(contents[mana.id]))


func test_the_chosen_individual_changes_color_in_place_and_stays_in_the_bag() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var battle: Battle = _battle(card, [R, B, Y, R] as Array[int])
	var position: int = battle.preview_candidates(_request(battle, card))[0]
	var before: Array[int] = battle.hero.bag.tokens()
	var new_color: int = B if before[position] != B else Y

	assert_true(battle.play(_request(battle, card, _choice(position, new_color))).is_ok())

	var after: Array[int] = battle.hero.bag.tokens()
	assert_eq(after.size(), 4)
	for i in 4:
		assert_eq(after[i], new_color if i == position else before[i])
	# 抽選・消費はしない。
	assert_eq(battle.hero.bag.remaining_count(), 4)
	assert_eq(battle.hero.available_mana.size(), 0)


func test_the_composition_follows_so_the_change_lasts_through_the_refills_of_the_battle() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var composition: Array[int] = [R, R, B, Y]
	# 現袋は赤と青の2個だけなので、候補は両方（位置0・1）。
	var battle: Battle = _battle(card, [R, B] as Array[int], composition)
	assert_eq(battle.preview_candidates(_request(battle, card)).size(), 2)

	assert_true(battle.play(_request(battle, card, _choice(0, Y))).is_ok())

	# 現袋の赤が黄に。補充用構成の赤1個も黄に（もう1個の赤は残る）。
	assert_eq(battle.hero.bag.tokens(), [Y, B] as Array[int])
	assert_eq(battle.hero.bag.refill_composition, [Y, R, B, Y] as Array[int])
	# 袋を引き切って詰め直すと、変えた構成の袋になる（この戦闘の間）。
	battle.end_turn([])
	battle.end_turn([])
	var refilled: Array[int] = []
	for mana in battle.hero.available_mana:
		refilled.append(mana.color)
	for token in battle.hero.bag.tokens():
		refilled.append(token)
	refilled.sort()
	# 古い袋の黄・青と、詰め直した袋（黄・赤・青・黄）がそろう。変える前の構成なら赤が3個になる。
	assert_eq(refilled, [R, B, B, Y, Y, Y] as Array[int])


func test_a_bomb_or_white_can_be_changed_to_any_normal_color_and_the_composition_records_the_plain_color() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	for special in [BagToken.bombed(R, false), BagToken.whitened(R)]:
		var battle: Battle = _battle(card, [special] as Array[int], [R, B, Y] as Array[int])
		assert_eq(battle.preview_candidates(_request(battle, card)), [0])

		assert_true(battle.play(_request(battle, card, _choice(0, R))).is_ok())

		# 爆弾・白だった個体が通常の赤に戻り、補充用構成は指定した通常色だけを記録する（元の赤の個体が赤のまま）。
		assert_eq(battle.hero.bag.tokens(), [R] as Array[int])
		assert_eq(battle.hero.bag.refill_composition, [R, B, Y] as Array[int])


func test_changing_to_the_same_color_is_not_allowed_for_a_normal_color() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var battle: Battle = _battle(card, [R] as Array[int])

	assert_false(battle.can_play(_request(battle, card, _choice(0, R))))
	assert_true(battle.can_play(_request(battle, card, _choice(0, B))))


func test_a_position_that_was_not_offered_or_a_malformed_choice_is_rejected_without_changing_anything() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var battle: Battle = _battle(card, [R, B, Y, R, B, Y] as Array[int])
	var candidates: Array = battle.preview_candidates(_request(battle, card))
	var not_offered: int = 0
	while candidates.has(not_offered):
		not_offered += 1
	var before: String = S.snapshot(battle)

	for choice in [_choice(not_offered, B), 3, null, {"mana": candidates[0]}, {"mana": candidates[0], "color": 9}, {"mana": candidates[0], "color": Y, "x": 1}]:
		assert_false(battle.play(_request(battle, card, choice)).is_ok())

	assert_eq(S.snapshot(battle), before)
	assert_eq(battle.hero.bag.tokens(), [R, B, Y, R, B, Y] as Array[int])


func test_cancelling_uses_neither_the_card_nor_the_random_nor_the_mana() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var battle: Battle = _battle(card, [R, B, Y] as Array[int])
	var random: DeterministicRandom = battle._random
	var state_before: RandomState = random.get_state()

	battle.preview_candidates(_request(battle, card))
	battle.choice_prompts(_request(battle, card))

	assert_eq(random.get_state().s0, state_before.s0)
	assert_false(battle.hero.is_used(card.key))
	assert_eq(battle.hero.available_mana.size(), 1)


func test_confirming_spends_the_card_and_the_mana() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var battle: Battle = _battle(card, [R, B, Y] as Array[int])
	var position: int = battle.preview_candidates(_request(battle, card))[0]
	var color: int = B if battle.hero.bag.tokens()[position] != B else R

	battle.play(_request(battle, card, _choice(position, color)))

	assert_true(battle.hero.is_used(card.key))
	assert_eq(battle.hero.available_mana.size(), 0)


func test_an_empty_bag_is_refilled_from_the_composition_first() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var battle: Battle = _battle(card, [] as Array[int], [R, B, Y] as Array[int])

	var candidates: Array = battle.preview_candidates(_request(battle, card))

	assert_eq(candidates.size(), 2)
	# 提示の時点では袋は空のまま（補充は確定で行う）。
	assert_eq(battle.hero.bag.remaining_count(), 0)
	var position: int = candidates[0]
	var original: int = [R, B, Y][position]
	var target: int = B if original != B else R
	assert_true(battle.play(_request(battle, card, _choice(position, target))).is_ok())
	assert_eq(battle.hero.bag.remaining_count(), 3)
	assert_eq(battle.hero.bag.tokens()[position], target)


func test_an_enhancement_stays_on_the_individual_when_its_color_changes() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var battle: Battle = _battle(card, [BagToken.normal(R, ManaEnhancement.DEFENSE)] as Array[int], [BagToken.normal(R, ManaEnhancement.DEFENSE)] as Array[int])

	assert_true(battle.play(_request(battle, card, _choice(0, B))).is_ok())

	assert_eq(battle.hero.bag.tokens(), [BagToken.normal(B, ManaEnhancement.DEFENSE)] as Array[int])
	assert_eq(battle.hero.bag.refill_composition, [BagToken.normal(B, ManaEnhancement.DEFENSE)] as Array[int])


func test_the_reserve_bag_of_a_revealed_sequence_changes_only_the_corresponding_color() -> void:
	var bag := ManaBag.create_ordered([R, B, Y] as Array[int], 3, [R, B] as Array[int], [Y, R, B] as Array[int])
	var combatant_setup := CombatantSetup.new(S.HP, S.hand(), [R, B, Y] as Array[int], 3, 2, [] as Array[CombatantTrait], true)
	var combatant: Combatant = Combatant.create(combatant_setup, null)
	combatant.bag = bag
	var builder_hero: Combatant = combatant
	var battle: Battle = Battle.from_state(builder_hero, Combatant.create(S.setup(), null), Side.HERO, S.ScriptedRandom.new())

	assert_true(battle.reorganize(Side.HERO, 0, Y))

	# 現袋の先頭の赤→黄。対応する予約袋の赤も黄に（位置は保つ）。補充用構成の赤も黄に。
	assert_eq(bag.tokens(), [Y, B] as Array[int])
	assert_eq(bag.reserve_tokens(), [Y, Y, B] as Array[int])
	assert_eq(bag.refill_composition, [Y, B, Y] as Array[int])
