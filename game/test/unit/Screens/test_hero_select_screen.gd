extends GutTest
## 英雄選択画面（シーン）。候補3人の表示・選択と再クリック解除・未選択では確定できない・確定は1回だけ。

var _started: Array = []


func _make() -> HeroSelectScreen:
	_started.clear()
	var selection := HeroSelection.generate(HeroLoadout.looks, 1)
	var screen := HeroSelectScreen.create(selection, func(hero: Hero) -> void: _started.append(hero))
	add_child_autofree(screen)
	return screen


func _cards(screen: HeroSelectScreen) -> Array:
	return (screen.find_child("CandidateRow", true, false) as Node).get_children()


func _start_button(screen: HeroSelectScreen) -> Button:
	return screen.find_child("StartButton", true, false) as Button


func test_shows_three_candidates_and_cannot_start_without_selection() -> void:
	var screen := _make()
	assert_eq(_cards(screen).size(), 3)
	assert_true(_start_button(screen).disabled)


func test_select_toggle_and_confirm_once() -> void:
	var screen := _make()
	var cards := _cards(screen)
	cards[1].pressed.emit()
	assert_false(_start_button(screen).disabled)
	assert_eq(cards[1].theme_type_variation, &"SelectedCandidateCard")
	assert_eq(cards[0].theme_type_variation, &"CandidateCard")

	cards[0].pressed.emit()
	assert_eq(cards[1].theme_type_variation, &"CandidateCard")
	assert_eq(cards[0].theme_type_variation, &"SelectedCandidateCard")

	cards[0].pressed.emit()
	assert_true(_start_button(screen).disabled)

	cards[2].pressed.emit()
	_start_button(screen).pressed.emit()
	_start_button(screen).pressed.emit()
	assert_eq(_started.size(), 1)
	assert_true(_start_button(screen).disabled)
