extends GutTest
## 勝利報酬画面（シーン）：通貨と候補の表示・選択と再クリック解除・未選択では獲得できない・獲得／見送りは1回だけ・上限での交換とキャンセル。

var _claims: Array = []
var _skips: int = 0
var _suspended: int = 0
var _retired: int = 0


func _new_run() -> RunState:
	var hero: Hero = HeroSelection.generate(HeroLoadout.looks, 1).candidates[0]
	return RunState.start(hero, HeroLoadout.kit(hero.style), EnemyRoster.encounters, 12345)


## 先頭の選択肢を選んで進める（戦闘は勝利して、候補があれば先頭を獲得）。報酬の段階で止めずに、所持カードを増やす。
func _fill_to(run: RunState, count: int) -> void:
	while run.card_count() < count:
		run.move_to(run.choices[0].id, EnemyRoster.encounters)
		if run.phase == RunPhase.BATTLE:
			run.finish_battle_hp(30, 0, RewardCatalog.pool())
			if run.reward_offer.cards.is_empty():
				run.skip_reward()
			else:
				run.claim_reward(0)
		else:
			run.finish_event()


func _at_reward(run: RunState = _new_run()) -> RunState:
	run.move_to(run.choices[0].id, EnemyRoster.encounters)
	while run.phase != RunPhase.BATTLE:
		run.finish_event()
		run.move_to(run.choices[0].id, EnemyRoster.encounters)
	run.finish_battle_hp(30, 0, RewardCatalog.pool())
	return run


func _make(run: RunState) -> RewardScreen:
	_claims.clear()
	_skips = 0
	_suspended = 0
	_retired = 0
	var screen := RewardScreen.create(
		run,
		func(index: int, replace_id: int) -> void: _claims.append([index, replace_id]),
		func() -> void: _skips += 1,
		func() -> void: _suspended += 1,
		func() -> void: _retired += 1)
	add_child_autofree(screen)
	return screen


func _cards(screen: Node) -> Array:
	return (screen.find_child("CandidateRow", true, false) as Node).get_children()


func _button(screen: Node, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func test_only_a_run_in_the_reward_phase_makes_a_screen() -> void:
	assert_null(RewardScreen.create(_new_run(), Callable(), Callable(), Callable(), Callable()))
	assert_push_error("報酬の段階のランが指定されていません。")


func test_shows_the_gold_gained_and_three_candidates() -> void:
	var run := _at_reward()
	var screen := _make(run)

	assert_eq((screen.find_child("GainLabel", true, false) as Label).text, "通貨 +20")
	assert_eq((screen.find_child("StatusLabel", true, false) as Label).text, "所持金 20　　HP 32 / 40")
	assert_eq(_cards(screen).size(), 3)
	for i in 3:
		assert_eq((_cards(screen)[i] as RewardCardButton).card_id, run.reward_offer.cards[i])
	assert_true(_button(screen, "ConfirmButton").disabled)
	assert_false(_button(screen, "SkipButton").disabled)


func test_select_with_a_gold_frame_toggle_off_and_cannot_claim_without_a_selection() -> void:
	var screen := _make(_at_reward())
	var cards := _cards(screen)

	cards[1].pressed.emit()
	assert_eq(cards[1].theme_type_variation, &"SelectedCandidateCard")
	assert_eq(cards[0].theme_type_variation, &"CandidateCard")
	assert_false(_button(screen, "ConfirmButton").disabled)

	cards[0].pressed.emit()
	assert_eq(cards[1].theme_type_variation, &"CandidateCard")
	assert_eq(cards[0].theme_type_variation, &"SelectedCandidateCard")

	cards[0].pressed.emit()
	assert_eq(cards[0].theme_type_variation, &"CandidateCard")
	assert_true(_button(screen, "ConfirmButton").disabled)
	_button(screen, "ConfirmButton").pressed.emit()
	assert_eq(_claims.size(), 0)


func test_claiming_notifies_the_chosen_index_once_without_an_exchange_below_the_limit() -> void:
	var screen := _make(_at_reward())
	_cards(screen)[2].pressed.emit()

	_button(screen, "ConfirmButton").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	_button(screen, "SkipButton").pressed.emit()

	assert_eq(_claims, [[2, 0]])
	assert_eq(_skips, 0)
	assert_true(_button(screen, "ConfirmButton").disabled)


func test_skipping_notifies_once_even_with_a_selection() -> void:
	var screen := _make(_at_reward())
	_cards(screen)[0].pressed.emit()

	_button(screen, "SkipButton").pressed.emit()
	_button(screen, "SkipButton").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()

	assert_eq(_skips, 1)
	assert_eq(_claims.size(), 0)


func test_at_the_limit_claiming_opens_the_exchange_and_cancelling_keeps_the_offer_and_the_selection() -> void:
	var run := _new_run()
	_fill_to(run, RewardRules.MAX_CARDS)
	_at_reward(run)
	var screen := _make(run)
	var offer: Array[String] = run.reward_offer.cards
	_cards(screen)[1].pressed.emit()

	_button(screen, "ConfirmButton").pressed.emit()

	var dialog := screen.find_child("ExchangeDialog", true, false) as ExchangeDialog
	assert_not_null(dialog)
	assert_eq(_claims.size(), 0)
	assert_true((dialog.find_child("ConfirmButton", true, false) as Button).disabled)

	(dialog.find_child("CancelButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame

	assert_null(screen.find_child("ExchangeDialog", true, false))
	assert_eq(_claims.size(), 0)
	assert_eq(_skips, 0)
	assert_eq(run.reward_offer.cards, offer)
	assert_eq(run.card_count(), RewardRules.MAX_CARDS)
	assert_eq(_cards(screen)[1].theme_type_variation, &"SelectedCandidateCard")
	assert_false(_button(screen, "ConfirmButton").disabled)


func test_at_the_limit_choosing_a_card_to_give_up_claims_with_its_id_and_the_selection_can_be_cleared() -> void:
	var run := _new_run()
	_fill_to(run, RewardRules.MAX_CARDS)
	_at_reward(run)
	var screen := _make(run)
	_cards(screen)[0].pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	var dialog := screen.find_child("ExchangeDialog", true, false) as ExchangeDialog
	var owned: Array = (dialog.find_child("DeckRow", true, false).get_children() + dialog.find_child("ReserveRow", true, false).get_children())
	assert_eq(owned.size(), RewardRules.MAX_CARDS)
	var confirm := dialog.find_child("ConfirmButton", true, false) as Button

	owned[2].pressed.emit()
	assert_eq(owned[2].theme_type_variation, &"SelectedCandidateCard")
	assert_false(confirm.disabled)
	owned[2].pressed.emit()
	assert_eq(dialog.selected_id(), 0)
	assert_true(confirm.disabled)

	owned[7].pressed.emit()
	owned[6].pressed.emit()
	assert_eq(owned[7].theme_type_variation, &"CandidateCard")
	confirm.pressed.emit()
	confirm.pressed.emit()

	var expected_id: int = (run.deck + run.reserve)[6].id
	assert_eq(_claims, [[0, expected_id]])


func test_the_menu_button_opens_the_run_menu_once() -> void:
	var screen := _make(_at_reward())

	_button(screen, "MenuButton").pressed.emit()
	_button(screen, "MenuButton").pressed.emit()

	assert_eq(screen.get_children().filter(func(n: Node) -> bool: return n is RunMenu).size(), 1)
