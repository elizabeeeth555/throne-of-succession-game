extends GutTest
## 画面共通の選択強調・解除・無効状態（M4-UI-002）：選択中は金枠と✓、解除で元に戻る、未選択の無効は減光、選択中の無効は金枠のまま。


func _button() -> Button:
	var button := Button.new()
	add_child_autofree(button)
	return button


func _tick(button: Button) -> Control:
	return button.find_child("TickBadge", true, false) as Control


func test_selecting_shows_the_gold_frame_and_a_tick() -> void:
	var button := _button()
	ChoiceState.apply(button, true)
	assert_eq(button.theme_type_variation, ChoiceState.SELECTED)
	assert_not_null(_tick(button))
	assert_true(_tick(button).visible)
	assert_false(button.disabled)
	assert_false(ChoiceState.is_dimmed(button))


func test_clearing_the_selection_restores_the_normal_look() -> void:
	var button := _button()
	ChoiceState.apply(button, true)
	ChoiceState.apply(button, false)
	assert_eq(button.theme_type_variation, ChoiceState.NORMAL)
	assert_false(_tick(button).visible)


func test_the_tick_is_added_only_once() -> void:
	var button := _button()
	ChoiceState.apply(button, true)
	ChoiceState.apply(button, false)
	ChoiceState.apply(button, true)
	var ticks := button.find_children("TickBadge*", "", true, false)
	assert_eq(ticks.size(), 1)


func test_an_unselected_button_never_gets_a_tick() -> void:
	var button := _button()
	ChoiceState.apply(button, false)
	assert_null(_tick(button))


func test_a_disabled_unselected_choice_is_dimmed() -> void:
	var button := _button()
	ChoiceState.apply(button, false, false)
	assert_true(button.disabled)
	assert_true(ChoiceState.is_dimmed(button))
	assert_almost_eq(button.modulate.a, 0.38, 0.001)


func test_a_disabled_selected_choice_keeps_the_gold_frame_undimmed() -> void:
	var button := _button()
	ChoiceState.apply(button, true, false)
	assert_true(button.disabled)
	assert_eq(button.theme_type_variation, ChoiceState.SELECTED)
	assert_false(ChoiceState.is_dimmed(button))


func test_enabling_again_removes_the_dimming() -> void:
	var button := _button()
	ChoiceState.apply(button, false, false)
	ChoiceState.apply(button, false, true)
	assert_false(button.disabled)
	assert_false(ChoiceState.is_dimmed(button))


func test_a_tab_can_be_selected_without_a_tick() -> void:
	var button := _button()
	ChoiceState.apply(button, true, true, false)
	assert_eq(button.theme_type_variation, ChoiceState.SELECTED)
	assert_null(_tick(button))


func test_a_part_with_its_own_tick_badge_reuses_it() -> void:
	var card := RewardCardButton.create(CardInstance.new(1, CardCatalog.get_definition(CardCatalog.all()[0].id), false))
	add_child_autofree(card)
	card.set_selected(true)
	assert_eq(card.find_children("TickBadge*", "", true, false).size(), 1)
	assert_true(_tick(card).visible)
	card.set_selected(false)
	assert_false(_tick(card).visible)
