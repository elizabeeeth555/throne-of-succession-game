extends GutTest
## 編成モーダル（シーン）：デッキと控えの区別・2回順に選んで位置交換・同じカードで解除・成立時の即時反映・部品の使い回し・閲覧専用の袋と刻印・閉じる通知。

var _swaps: Array = []
var _closed: int = 0


## 控えに3枚あるラン（マップを選ぶ段階）。
func _new_run() -> RunState:
	var hero: Hero = HeroSelection.generate(HeroLoadout.looks, 1).candidates[0]
	var run := RunState.start(hero, HeroLoadout.kit(hero.style), EnemyRoster.encounters, 12345)
	while run.reserve.size() < 3:
		if run.phase == RunPhase.MAP:
			run.move_to(run.choices[0].id, EnemyRoster.encounters)
		if run.phase == RunPhase.BATTLE:
			run.finish_battle_hp(30, 0, RewardCatalog.pool())
			if run.reward_offer.cards.is_empty():
				run.skip_reward()
			else:
				run.claim_reward(0)
		elif run.phase == RunPhase.EVENT:
			if run.is_card_event():
				run.skip_reward()
			else:
				run.finish_event()
	return run


func _make(run: RunState) -> DeckDialog:
	_swaps.clear()
	_closed = 0
	var dialog := DeckDialog.create(run, func(first_id: int, second_id: int) -> String:
		_swaps.append([first_id, second_id])
		return run.swap_cards(first_id, second_id))
	dialog.closed.connect(func() -> void: _closed += 1)
	add_child_autofree(dialog)
	return dialog


func _row_ids(dialog: DeckDialog, row_name: String) -> Array:
	var ids: Array = []
	for button: RewardCardButton in dialog.find_child(row_name, true, false).get_children():
		for id: int in dialog._buttons:
			if dialog._buttons[id] == button:
				ids.append(id)
	return ids


func _press(dialog: DeckDialog, card_id: int) -> void:
	dialog.button_of(card_id).pressed.emit()


func _is_selected(dialog: DeckDialog, card_id: int) -> bool:
	return dialog.button_of(card_id).theme_type_variation == &"SelectedCandidateCard"


func test_the_deck_and_the_reserve_are_shown_separately_in_order() -> void:
	var run := _new_run()
	var dialog := _make(run)

	assert_eq(_row_ids(dialog, "DeckRow"), run.deck.map(func(c: RunCard) -> int: return c.id))
	assert_eq(_row_ids(dialog, "ReserveRow"), run.reserve.map(func(c: RunCard) -> int: return c.id))
	assert_eq(_row_ids(dialog, "DeckRow").size(), 5)
	assert_eq(_row_ids(dialog, "ReserveRow").size(), 3)


func test_the_bag_and_the_inscription_are_view_only() -> void:
	var dialog := _make(_new_run())

	assert_string_contains((dialog.find_child("BagLabel", true, false) as Label).text, "赤3")
	assert_ne((dialog.find_child("InscriptionLabel", true, false) as Label).text, "刻印　")
	# 袋と刻印はボタンではない（押して変えられない）。
	assert_true(dialog.find_child("BagLabel", true, false) is Label)
	assert_true(dialog.find_child("InscriptionLabel", true, false) is Label)


func test_the_first_selection_is_highlighted_and_the_same_card_clears_it() -> void:
	var run := _new_run()
	var dialog := _make(run)
	var id: int = run.deck[1].id

	_press(dialog, id)
	assert_eq(dialog.selected_id(), id)
	assert_true(_is_selected(dialog, id))

	_press(dialog, id)
	assert_eq(dialog.selected_id(), 0)
	assert_false(_is_selected(dialog, id))
	assert_true(_swaps.is_empty())


func test_selecting_two_deck_cards_swaps_them_at_once() -> void:
	var run := _new_run()
	var dialog := _make(run)
	var deck: Array = run.deck.map(func(c: RunCard) -> int: return c.id)
	var first_buttons: Array = _row_ids(dialog, "DeckRow").map(func(id: int) -> Object: return dialog.button_of(id))

	_press(dialog, deck[0])
	_press(dialog, deck[2])

	assert_eq(_swaps, [[deck[0], deck[2]]])
	assert_eq(_row_ids(dialog, "DeckRow"), [deck[2], deck[1], deck[0], deck[3], deck[4]])
	assert_eq(dialog.selected_id(), 0)
	for id: int in deck:
		assert_false(_is_selected(dialog, id))
	# 部品は作り直さず、並べ直すだけ。
	assert_eq(_row_ids(dialog, "DeckRow").map(func(id: int) -> Object: return dialog.button_of(id)).size(), first_buttons.size())
	for button in first_buttons:
		assert_true(is_instance_valid(button))
		assert_not_null(button.get_parent())


func test_selecting_a_deck_card_and_a_reserve_card_trades_them_across_the_areas() -> void:
	var run := _new_run()
	var dialog := _make(run)
	var deck: Array = run.deck.map(func(c: RunCard) -> int: return c.id)
	var reserve: Array = run.reserve.map(func(c: RunCard) -> int: return c.id)
	var deck_button := dialog.button_of(deck[4])
	var reserve_button := dialog.button_of(reserve[0])

	_press(dialog, reserve[0])
	_press(dialog, deck[4])

	assert_eq(_row_ids(dialog, "DeckRow"), [deck[0], deck[1], deck[2], deck[3], reserve[0]])
	assert_eq(_row_ids(dialog, "ReserveRow"), [deck[4], reserve[1], reserve[2]])
	assert_same(dialog.button_of(deck[4]), deck_button)
	assert_same(dialog.button_of(reserve[0]), reserve_button)
	assert_eq(_row_ids(dialog, "DeckRow").size(), 5)
	assert_eq(run.deck[4].id, reserve[0])


func test_two_reserve_cards_can_be_reordered() -> void:
	var run := _new_run()
	var dialog := _make(run)
	var reserve: Array = run.reserve.map(func(c: RunCard) -> int: return c.id)

	_press(dialog, reserve[0])
	_press(dialog, reserve[2])

	assert_eq(_row_ids(dialog, "ReserveRow"), [reserve[2], reserve[1], reserve[0]])


func test_closing_with_an_unconfirmed_selection_changes_nothing() -> void:
	var run := _new_run()
	var dialog := _make(run)
	var deck: Array = run.deck.map(func(c: RunCard) -> int: return c.id)

	_press(dialog, deck[1])
	(dialog.find_child("CloseButton", true, false) as Button).pressed.emit()

	assert_eq(_closed, 1)
	assert_true(_swaps.is_empty())
	assert_eq(run.deck.map(func(c: RunCard) -> int: return c.id), deck)


func _make_view(run: RunState) -> DeckDialog:
	_closed = 0
	var dialog := DeckDialog.create_view(run)
	dialog.closed.connect(func() -> void: _closed += 1)
	add_child_autofree(dialog)
	return dialog


func test_the_view_dialog_shows_everything_but_cannot_change_the_deck() -> void:
	var run := _new_run()
	var deck: Array = run.deck.map(func(c: RunCard) -> int: return c.id)
	var reserve: Array = run.reserve.map(func(c: RunCard) -> int: return c.id)
	var dialog := _make_view(run)

	assert_true(dialog.is_view_only())
	assert_eq(_row_ids(dialog, "DeckRow"), deck)
	assert_eq(_row_ids(dialog, "ReserveRow"), reserve)
	assert_string_contains((dialog.find_child("MessageLabel", true, false) as Label).text, "HP %d / %d" % [run.hp, RunState.MAX_HP])
	assert_string_contains((dialog.find_child("MessageLabel", true, false) as Label).text, "所持金 %d" % run.gold)
	assert_string_contains((dialog.find_child("BagLabel", true, false) as Label).text, "赤3")

	# 押しても選択も入れ替えも起きず、カードは減光しない（閲覧専用）。
	_press(dialog, deck[0])
	_press(dialog, deck[1])
	assert_eq(dialog.selected_id(), 0)
	assert_eq(run.deck.map(func(c: RunCard) -> int: return c.id), deck)
	assert_true(dialog.button_of(deck[0]).disabled)
	assert_eq(dialog.button_of(deck[0]).modulate.a, 1.0)
	assert_eq(dialog.button_of(deck[0]).theme_type_variation, &"CandidateCard")

	(dialog.find_child("CloseButton", true, false) as Button).pressed.emit()
	assert_eq(_closed, 1)


func test_the_equipped_inscription_shows_its_condition_and_effect() -> void:
	var run := _new_run()
	var dialog := _make_view(run)
	var detail := (dialog.find_child("InscriptionDetailLabel", true, false) as Label).text

	assert_string_contains(detail, "条件　" + InscriptionText.condition_name(run.inscription.condition))
	assert_string_contains(detail, InscriptionText.condition_rule(run.inscription.condition))
	assert_string_contains(detail, "効果　" + InscriptionText.effect_text(run.inscription.effect))
