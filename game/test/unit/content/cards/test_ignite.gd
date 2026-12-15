extends GutTest
## 点火（黄1・補助。1→3ダメージ。次カードで支払った赤1個を選んで返却、支払い赤なしでも消費、自ターン終了で失効）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


func _red_id(battle: Battle) -> int:
	return S.ids(battle, [ManaColor.RED])[0]


func test_it_deals_1_damage_and_the_upgraded_version_3_and_attaches_the_return_until_the_end_of_the_own_turn() -> void:
	for case in [[false, 1], [true, 3]]:
		var ignite := C.instance(1, CardCatalog.ignite, case[0])
		var battle: Battle = C.versus([ignite], [ManaColor.YELLOW])

		C.play(battle, ignite, [ManaColor.YELLOW])

		assert_eq(battle.enemy.hp, S.HP - case[1])
		assert_eq(C.keys_of(battle.hero.pending_effects), ["ignite"])
		assert_eq(battle.hero.pending_effects[0].expiry(), PendingEffectExpiry.OWNER_TURN_END)


func test_it_is_a_support_card_so_the_direct_damage_does_not_count_as_an_attack_card() -> void:
	assert_eq(CardCatalog.ignite.kind, CardKind.SUPPORT)


func test_the_chosen_red_paid_for_the_next_card_returns_to_the_usable_mana_and_the_return_is_consumed() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var slash := C.instance(2, CardCatalog.slash)
	var second_slash := C.instance(3, CardCatalog.slash)
	var battle: Battle = C.versus([ignite, slash, second_slash], [ManaColor.YELLOW, ManaColor.RED])
	C.play(battle, ignite, [ManaColor.YELLOW])
	var red: int = _red_id(battle)

	assert_true(C.play_with(battle, slash, [ManaColor.RED], null, [], {"ignite": red}).is_ok())

	assert_eq(S.ids_of(battle.hero.available_mana), [red])
	assert_eq(battle.hero.pending_effects.size(), 0)
	# 返却した赤で、別のカードをもう一度使える。
	C.play(battle, second_slash, [ManaColor.RED])
	assert_eq(battle.enemy.hp, S.HP - 1 - 5 - 5)


func test_when_red_is_paid_the_return_target_must_be_chosen() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var slash := C.instance(2, CardCatalog.slash)
	var battle: Battle = C.versus([ignite, slash], [ManaColor.YELLOW, ManaColor.RED])
	C.play(battle, ignite, [ManaColor.YELLOW])
	var request := PlayRequest.new(slash.key, S.ids(battle, [ManaColor.RED]))

	assert_false(battle.can_play(request))
	assert_true(battle.can_play_before_choosing(request))
	assert_false(battle.play(request).is_ok())
	var prompts: Array[ChoicePrompt] = battle.choice_prompts(request)
	assert_eq(prompts.size(), 1)
	assert_eq(prompts[0].kind, ChoicePromptKind.RETURN_PAID_RED)
	assert_eq(S.ids_of(prompts[0].options), [_red_id(battle)])


func test_nothing_changes_when_the_choice_is_missing_or_not_a_paid_red() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var heavy := C.instance(2, CardCatalog.heavy_blow)
	var battle: Battle = C.versus([ignite, heavy], [ManaColor.YELLOW, ManaColor.RED, ManaColor.RED, ManaColor.BLUE])
	C.play(battle, ignite, [ManaColor.YELLOW])
	var before: String = S.snapshot(battle)
	var blue: int = S.ids(battle, [ManaColor.BLUE])[0]

	assert_false(C.play_with(battle, heavy, [ManaColor.RED, ManaColor.RED], null, [], {"ignite": blue}).is_ok())
	assert_false(C.play_with(battle, heavy, [ManaColor.RED, ManaColor.RED], null, [], {"ignite": 999}).is_ok())
	assert_false(C.play_with(battle, heavy, [ManaColor.RED, ManaColor.RED], null, [], {"ignite": "x"}).is_ok())
	assert_false(C.play_with(battle, heavy, [ManaColor.RED, ManaColor.RED]).is_ok())

	assert_eq(S.snapshot(battle), before)


func test_one_of_two_reds_is_chosen_and_the_carried_one_keeps_its_carried_property() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var heavy := C.instance(2, CardCatalog.heavy_blow)
	var battle: Battle = C.versus([ignite, heavy], [ManaColor.RED, ManaColor.YELLOW], {"carried": [ManaColor.RED]})
	C.play(battle, ignite, [ManaColor.YELLOW])
	var carried_red: Mana = battle.hero.available_mana[0]
	assert_true(carried_red.is_carried)
	var request := PlayRequest.new(heavy.key, [battle.hero.available_mana[0].id, battle.hero.available_mana[1].id] as Array[int])

	# 2個の赤が選択肢に並ぶ。
	assert_eq(battle.choice_prompts(request)[0].options.size(), 2)
	assert_true(battle.play(PlayRequest.new(heavy.key, request.payment, null, [], {"ignite": carried_red.id})).is_ok())

	assert_eq(battle.hero.available_mana.size(), 1)
	assert_true(battle.hero.available_mana[0].equals(carried_red))


func test_without_red_in_the_payment_there_is_no_choice_and_the_return_is_still_consumed() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var ward := C.instance(2, CardCatalog.ward)
	var battle: Battle = C.versus([ignite, ward], [ManaColor.YELLOW, ManaColor.BLUE])
	C.play(battle, ignite, [ManaColor.YELLOW])

	assert_eq(battle.choice_prompts(PlayRequest.new(ward.key, S.ids(battle, [ManaColor.BLUE]))).size(), 0)
	assert_true(C.play(battle, ward, [ManaColor.BLUE]).is_ok())

	assert_eq(battle.hero.available_mana.size(), 0)
	assert_eq(battle.hero.pending_effects.size(), 0)


func test_an_unrequested_choice_is_refused() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var ward := C.instance(2, CardCatalog.ward)
	var battle: Battle = C.versus([ignite, ward], [ManaColor.YELLOW, ManaColor.BLUE])
	C.play(battle, ignite, [ManaColor.YELLOW])

	assert_false(C.play_with(battle, ward, [ManaColor.BLUE], null, [], {"ignite": 1}).is_ok())


func test_the_return_is_not_chosen_for_the_card_that_attached_it_and_expires_at_the_end_of_the_own_turn() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var battle: Battle = C.versus([ignite], [ManaColor.YELLOW])
	C.play(battle, ignite, [ManaColor.YELLOW])

	battle.end_turn([])

	assert_eq(battle.hero.pending_effects.size(), 0)


func test_a_second_ignite_can_be_used_while_the_return_remains_and_the_first_is_consumed_by_it() -> void:
	var first := C.instance(1, CardCatalog.ignite)
	var second := C.instance(2, CardCatalog.ignite)
	var battle: Battle = C.versus([first, second], [ManaColor.YELLOW, ManaColor.YELLOW])
	C.play(battle, first, [ManaColor.YELLOW])
	assert_true(C.can_play(battle, second, [ManaColor.YELLOW]))

	C.play(battle, second, [ManaColor.YELLOW])

	# 同名の待機効果は重ならないので、2枚目は付けず、1枚目は2枚目の使用で消費される。
	assert_eq(battle.enemy.hp, S.HP - 2)
	assert_eq(battle.hero.pending_effects.size(), 0)
