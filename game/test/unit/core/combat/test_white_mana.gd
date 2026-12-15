extends GutTest
## 白マナ（M4-BAT-003・M4-BAT-001）：支払い時は指定した1色として1枠を満たし、マナ自体は白のまま。個数は減免しない。
## 履歴・分岐・点火の返却は実際に払った色で判定する。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

const W: int = ManaColor.WHITE
const R: int = ManaColor.RED
const B: int = ManaColor.BLUE
const Y: int = ManaColor.YELLOW


func _request(battle: Battle, card: Playable, colors: Array, paid_as: Array[int] = []) -> PlayRequest:
	return PlayRequest.new(card.key, S.ids(battle, colors), null, [] as Array[int], {}, paid_as)


func test_a_white_pays_a_color_slot_as_that_color_and_stays_white() -> void:
	var slash := C.instance(1, CardCatalog.slash)
	var battle: Battle = C.versus([slash], [W])

	var outcome: PlayOutcome = battle.play(_request(battle, slash, [W]))

	assert_true(outcome.is_ok(), outcome.error)
	assert_eq(battle.enemy.hp, S.HP - 5)
	var record: PlayRecord = battle.hero.turn_record.plays[0]
	assert_eq(record.paid[0].color, W)
	assert_eq(record.paid_colors, [R] as Array[int])


func test_a_white_in_an_any_slot_needs_the_color_to_be_given() -> void:
	var strike := C.instance(1, CardCatalog.power_strike)
	var battle: Battle = C.versus([strike], [R, W])

	assert_false(battle.can_play(_request(battle, strike, [R, W])))
	assert_true(battle.can_play(_request(battle, strike, [R, W], [R, B] as Array[int])))
	assert_true(battle.can_play(_request(battle, strike, [R, W], [R, Y] as Array[int])))
	# 白でも、赤の枠は赤としてしか払えない。白以外は払う色を変えられない。
	assert_false(battle.can_play(_request(battle, strike, [R, W], [B, B] as Array[int])))
	assert_false(battle.can_play(_request(battle, strike, [R, W], [R, W] as Array[int])))
	assert_false(battle.can_play(_request(battle, strike, [W, R], [R, B] as Array[int])))


func test_one_white_cannot_pay_two_slots() -> void:
	var heavy := C.instance(1, CardCatalog.heavy_blow)
	var battle: Battle = C.versus([heavy], [W, R])
	var white: int = S.ids(battle, [W])[0]

	var both := PlayRequest.new(heavy.key, [white, white] as Array[int])

	assert_false(battle.can_play(both))
	assert_true(battle.can_play(_request(battle, heavy, [W, R])))


func test_the_branch_follows_the_color_the_white_was_paid_as() -> void:
	for case in [[R, 8, 0], [B, 0, 7], [Y, 4, 3]]:
		var branch := C.instance(1, CardCatalog.branch_art)
		var battle: Battle = C.versus([branch], [Y, W])

		var outcome: PlayOutcome = battle.play(_request(battle, branch, [Y, W], [Y, case[0]] as Array[int]))

		assert_true(outcome.is_ok(), outcome.error)
		assert_eq(battle.enemy.hp, S.HP - case[1])
		assert_eq(battle.hero.barrier, case[2])


func test_the_payment_options_list_each_color_a_white_can_be_paid_as() -> void:
	var strike := C.instance(1, CardCatalog.power_strike)
	var battle: Battle = C.versus([strike], [R, W])

	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, strike.key)

	# 赤1個＋任意の白（赤・青・黄として）の3通り。赤の枠に白、任意枠に赤の並びも別の支払い方になる（白→赤＋赤→任意）。
	var texts: Array[String] = []
	for option in options:
		texts.append(" / ".join(option.kinds.map(func(k: ManaKind) -> String: return GameText.mana_kind(k))))
	assert_true(texts.has("赤 / 白→赤"), str(texts))
	assert_true(texts.has("赤 / 白→青"), str(texts))
	assert_true(texts.has("赤 / 白→黄"), str(texts))
	assert_true(texts.has("白→赤 / 赤"), str(texts))
	assert_eq(options.size(), 4)


func test_a_selection_built_from_the_options_carries_the_paid_colors_into_the_request() -> void:
	var branch := C.instance(1, CardCatalog.branch_art)
	var battle: Battle = C.versus([branch], [Y, W])
	var selection: PaymentSelection = PaymentSelection.create(branch.key, PaymentOptions.options_for(battle, branch.key))

	# 任意枠は、黄そのもの、または白を赤・青・黄として払う4通り。
	assert_eq(selection.choices_for(1).size(), 4)
	assert_true(selection.select(1, ManaKind.new(W).paying_as(B)))
	assert_true(selection.select(0, ManaKind.new(Y)))
	var request: PlayRequest = selection.to_request()

	assert_eq(request.payment_colors, [Y, B] as Array[int])
	assert_true(battle.play(request).is_ok())
	assert_eq(battle.hero.barrier, 7)


func test_a_white_paid_for_a_red_can_be_chosen_for_the_return_of_ignite_and_comes_back_white() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var slash := C.instance(2, CardCatalog.slash)
	var second := C.instance(3, CardCatalog.slash)
	var battle: Battle = C.versus([ignite, slash, second], [Y, W])
	C.play(battle, ignite, [Y])
	var request: PlayRequest = _request(battle, slash, [W])

	var prompts: Array[ChoicePrompt] = battle.choice_prompts(request)

	assert_eq(prompts.size(), 1)
	assert_eq(prompts[0].kind, ChoicePromptKind.RETURN_PAID_RED)
	assert_eq(prompts[0].options[0].color, W)
	var white_id: int = prompts[0].options[0].id
	request.pending_choices = {"ignite": white_id}
	assert_true(battle.play(request).is_ok())
	var returned: Mana = battle.hero.available_mana[0]
	assert_eq(returned.id, white_id)
	assert_eq(returned.color, W)
	# 返した白で、別のカードをもう一度払える。
	assert_true(battle.play(_request(battle, second, [W])).is_ok())


func test_a_white_paid_as_blue_is_not_offered_to_the_return_of_red() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var ward := C.instance(2, CardCatalog.ward)
	var battle: Battle = C.versus([ignite, ward], [Y, W])
	C.play(battle, ignite, [Y])

	var request: PlayRequest = _request(battle, ward, [W])

	assert_eq(battle.choice_prompts(request).size(), 0)
	assert_true(battle.can_play(request))


func test_the_play_history_records_the_paid_color_of_a_white() -> void:
	var ward := C.instance(1, CardCatalog.ward)
	var battle: Battle = C.versus([ward], [W])

	battle.play(_request(battle, ward, [W]))

	assert_true(battle.hero.turn_record.has_paid_color(B))
	assert_false(battle.hero.turn_record.has_paid_color(W))
	assert_false(battle.hero.turn_record.has_paid_color(R))


func test_an_unused_white_is_saved_as_a_white_and_carried_over_as_white() -> void:
	var battle: Battle = C.versus([], [W, R])
	var white: Mana = battle.hero.available_mana[0]

	assert_eq(battle.end_turn([white.id] as Array[int]), "")
	battle.end_turn([])

	var carried: Mana = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.is_carried)[0]
	assert_eq(carried.color, W)
	assert_true(carried.is_carried)
