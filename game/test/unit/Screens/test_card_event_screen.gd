extends GutTest
## カード獲得イベント画面（シーン）：流派クリックで候補確定（流派は変えられない）・見送り可（流派選択前も）・選択は金枠・再クリック解除・未選択では確定できない。

var _styles: Array = []
var _claims: Array = []
var _skips: int = 0


func _at_card_event() -> RunState:
	var hero: Hero = HeroSelection.generate(HeroLoadout.looks, 1).candidates[0]
	var run := RunState.start(hero, HeroLoadout.kit(hero.style), EnemyRoster.encounters, 12345)
	while not run.is_card_event():
		var choice: MapNode = run.choices[0]
		for candidate in run.choices:
			if candidate.kind == MapNodeKind.CARD_ACQUISITION:
				choice = candidate
		run.move_to(choice.id, EnemyRoster.encounters)
		if run.phase == RunPhase.BATTLE:
			run.finish_battle_hp(30, 0, RewardCatalog.pool())
			run.skip_reward()
		elif not run.is_card_event():
			run.finish_event()
	return run


func _make(run: RunState) -> CardEventScreen:
	_styles.clear()
	_claims.clear()
	_skips = 0
	var screen := CardEventScreen.create(
		run,
		func(style: int) -> void: _styles.append(style),
		func(index: int, replace_id: int) -> void: _claims.append([index, replace_id]),
		func() -> void: _skips += 1,
		Callable(),
		Callable())
	add_child_autofree(screen)
	return screen


func _cards(screen: Node) -> Array:
	return (screen.find_child("CandidateRow", true, false) as Node).get_children()


func _button(screen: Node, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func test_only_the_card_event_makes_a_screen() -> void:
	var hero: Hero = HeroSelection.generate(HeroLoadout.looks, 1).candidates[0]
	var run := RunState.start(hero, HeroLoadout.kit(hero.style), EnemyRoster.encounters, 1)
	assert_null(CardEventScreen.create(run, Callable(), Callable(), Callable(), Callable(), Callable()))
	assert_push_error("カード獲得イベント中のランが指定されていません。")


func test_before_choosing_a_style_there_are_no_candidates_and_the_styles_can_be_chosen() -> void:
	var screen := _make(_at_card_event())

	assert_eq(_cards(screen).size(), 0)
	assert_true(_button(screen, "ConfirmButton").disabled)
	assert_false(_button(screen, "SkipButton").disabled)
	for node_name in ["PowerStyleButton", "GuardStyleButton", "TechniqueStyleButton"]:
		assert_false(_button(screen, node_name).disabled)
	assert_true((screen.find_child("NoticeLabel", true, false) as Label).visible)


func test_clicking_a_style_notifies_once() -> void:
	var screen := _make(_at_card_event())

	_button(screen, "GuardStyleButton").pressed.emit()
	_button(screen, "PowerStyleButton").pressed.emit()
	_button(screen, "SkipButton").pressed.emit()

	assert_eq(_styles, [CardStyle.GUARD])
	assert_eq(_skips, 0)


func test_skipping_before_choosing_a_style_is_allowed() -> void:
	var screen := _make(_at_card_event())

	_button(screen, "SkipButton").pressed.emit()

	assert_eq(_skips, 1)


func test_after_a_style_is_chosen_the_candidates_are_shown_and_the_styles_are_fixed() -> void:
	var run := _at_card_event()
	run.choose_event_style(CardStyle.TECHNIQUE, RewardCatalog.pool())
	var screen := _make(run)

	assert_eq(_cards(screen).size(), 3)
	assert_false((screen.find_child("NoticeLabel", true, false) as Label).visible)
	assert_true(_button(screen, "PowerStyleButton").disabled)
	assert_true(_button(screen, "GuardStyleButton").disabled)
	assert_true(_button(screen, "TechniqueStyleButton").disabled)
	assert_eq(_button(screen, "TechniqueStyleButton").theme_type_variation, &"SelectedCandidateCard")
	assert_eq(_button(screen, "PowerStyleButton").theme_type_variation, &"CandidateCard")


func test_candidates_can_be_selected_cleared_claimed_once_and_skipped() -> void:
	var run := _at_card_event()
	run.choose_event_style(CardStyle.POWER, RewardCatalog.pool())
	var screen := _make(run)
	var cards := _cards(screen)

	cards[0].pressed.emit()
	assert_eq(cards[0].theme_type_variation, &"SelectedCandidateCard")
	cards[0].pressed.emit()
	assert_eq(cards[0].theme_type_variation, &"CandidateCard")
	assert_true(_button(screen, "ConfirmButton").disabled)

	cards[1].pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()

	assert_eq(_claims, [[1, 0]])
	assert_eq(_skips, 0)


func test_a_chosen_styles_candidates_are_only_that_style_or_rares() -> void:
	var run := _at_card_event()
	run.choose_event_style(CardStyle.GUARD, RewardCatalog.pool())
	var screen := _make(run)
	var rares: Array[String] = RewardCatalog.pool().rares()

	for card: RewardCardButton in _cards(screen):
		assert_true(rares.has(card.card_id) or CardCatalog.get_definition(card.card_id).style == CardStyle.GUARD, card.card_id)


func test_styles_are_shown_with_neutral_emblems() -> void:
	var screen := _make(_at_card_event())
	for node_name in ["PowerStyleButton", "GuardStyleButton", "TechniqueStyleButton"]:
		assert_not_null(_button(screen, node_name).icon, node_name)
	assert_ne(_button(screen, "PowerStyleButton").icon, _button(screen, "GuardStyleButton").icon)
	assert_ne(_button(screen, "GuardStyleButton").icon, _button(screen, "TechniqueStyleButton").icon)


func test_after_choosing_only_the_chosen_style_is_ticked_and_the_others_are_dimmed() -> void:
	var run := _at_card_event()
	run.choose_event_style(CardStyle.GUARD, RewardCatalog.pool())
	var screen := _make(run)
	var chosen := _button(screen, "GuardStyleButton")
	assert_false(ChoiceState.is_dimmed(chosen))
	assert_true((chosen.find_child("TickBadge", true, false) as Control).visible)
	assert_true(ChoiceState.is_dimmed(_button(screen, "PowerStyleButton")))
	assert_true(ChoiceState.is_dimmed(_button(screen, "TechniqueStyleButton")))


func test_the_run_view_opens_read_only_and_closing_keeps_the_selection() -> void:
	var run := _at_card_event()
	run.choose_event_style(CardStyle.POWER, RewardCatalog.pool())
	var screen := _make(run)
	var cards := _cards(screen)
	cards[1].pressed.emit()
	var deck_before: Array = run.deck.map(func(c: RunCard) -> int: return c.id)

	_button(screen, "RunViewButton").pressed.emit()
	_button(screen, "RunViewButton").pressed.emit()

	var dialogs: Array = screen.get_children().filter(func(n: Node) -> bool: return n is DeckDialog)
	assert_eq(dialogs.size(), 1)
	var dialog := dialogs[0] as DeckDialog
	assert_true(dialog.is_view_only())
	(dialog.find_child("CloseButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame

	assert_eq(screen.get_children().filter(func(n: Node) -> bool: return n is DeckDialog).size(), 0)
	assert_eq(cards[1].theme_type_variation, &"SelectedCandidateCard")
	assert_eq(cards[0].theme_type_variation, &"CandidateCard")
	assert_false(_button(screen, "ConfirmButton").disabled)
	assert_eq(run.deck.map(func(c: RunCard) -> int: return c.id), deck_before)
	assert_true(_claims.is_empty())
	assert_eq(_skips, 0)
