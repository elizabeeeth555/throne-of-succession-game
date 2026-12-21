extends GutTest
## マナ工房画面（シーン）：方式の選び直し・対象と強化種類の順序自由・再クリック解除・合法な選択が揃って確定・強化対象なしでは強化無効。

const R = preload("res://test/unit/core/run/run_test_support.gd")

var _adds: Array = []
var _enhances: Array = []


func _at_workshop() -> RunState:
	var run: RunState = R.start(1)
	while true:
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == MapNodeKind.MANA_WORKSHOP:
				node = candidate
		R.move_next(run, node.id.lane)
		if node.kind == MapNodeKind.MANA_WORKSHOP:
			return run
		R.clear(run)
	return run


func _make(run: RunState) -> ManaWorkshopScreen:
	_adds.clear()
	_enhances.clear()
	var screen := ManaWorkshopScreen.create(
		run,
		func(color: int) -> void: _adds.append(color),
		func(id: int, enhancement: int) -> void: _enhances.append([id, enhancement]),
		Callable(), Callable(), 0.0)
	add_child_autofree(screen)
	return screen


func _button(screen: Node, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func _bag(screen: Node) -> Array:
	return (screen.find_child("BagFlow", true, false) as Node).get_children()


func test_only_the_workshop_makes_a_screen() -> void:
	assert_null(ManaWorkshopScreen.create(R.start(), Callable(), Callable(), Callable(), Callable()))
	assert_push_error("マナ工房中のランが指定されていません。")


func test_nothing_can_be_confirmed_before_choosing() -> void:
	var screen := _make(_at_workshop())
	assert_true(_button(screen, "ConfirmButton").disabled)
	_button(screen, "AddModeButton").pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled)


func test_adding_a_colour_toggles_and_confirms_once() -> void:
	var screen := _make(_at_workshop())
	_button(screen, "AddModeButton").pressed.emit()
	_button(screen, "BlueButton").pressed.emit()
	assert_false(_button(screen, "ConfirmButton").disabled)
	_button(screen, "BlueButton").pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled)
	_button(screen, "YellowButton").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	assert_eq(_adds, [ManaColor.YELLOW])
	assert_eq(_enhances.size(), 0)


func test_enhancing_needs_both_target_and_kind_in_any_order() -> void:
	var run := _at_workshop()
	var screen := _make(run)
	_button(screen, "EnhanceModeButton").pressed.emit()
	_button(screen, "DefenseButton").pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled)
	_bag(screen)[2].pressed.emit()
	assert_false(_button(screen, "ConfirmButton").disabled)
	_bag(screen)[2].pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled)
	_bag(screen)[3].pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	assert_eq(_enhances, [[run.bag[3].id, ManaEnhancement.DEFENSE]])


func test_switching_the_method_clears_the_other_choice() -> void:
	var screen := _make(_at_workshop())
	_button(screen, "AddModeButton").pressed.emit()
	_button(screen, "RedButton").pressed.emit()
	_button(screen, "EnhanceModeButton").pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled)
	_button(screen, "AddModeButton").pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled)


func test_enhancing_is_disabled_without_a_target() -> void:
	var run := _at_workshop()
	for i in run.bag.size():
		run._bag[i] = PermanentMana.new(run.bag[i].id, run.bag[i].color, ManaEnhancement.ATTACK)
	var screen := _make(run)
	assert_true(_button(screen, "EnhanceModeButton").disabled)
	assert_true((screen.find_child("NoticeLabel", true, false) as Label).visible)
	_button(screen, "AddModeButton").pressed.emit()
	_button(screen, "RedButton").pressed.emit()
	assert_false(_button(screen, "ConfirmButton").disabled)


func test_an_enhanced_mana_cannot_be_chosen() -> void:
	var run := _at_workshop()
	run._bag[0] = PermanentMana.new(run.bag[0].id, run.bag[0].color, ManaEnhancement.ATTACK)
	var screen := _make(run)
	assert_true(_bag(screen)[0].disabled)
	assert_false(_bag(screen)[1].disabled)


func test_a_disabled_method_and_an_enhanced_mana_are_dimmed() -> void:
	var run := _at_workshop()
	run._bag[0] = PermanentMana.new(run.bag[0].id, run.bag[0].color, ManaEnhancement.ATTACK)
	var screen := _make(run)
	assert_false(ChoiceState.is_dimmed(_button(screen, "EnhanceModeButton")))
	_button(screen, "EnhanceModeButton").pressed.emit()
	assert_true(ChoiceState.is_dimmed(_bag(screen)[0]))
	assert_false(ChoiceState.is_dimmed(_bag(screen)[1]))

	for i in run.bag.size():
		run._bag[i] = PermanentMana.new(run.bag[i].id, run.bag[i].color, ManaEnhancement.ATTACK)
	var blocked := _make(run)
	assert_true(ChoiceState.is_dimmed(_button(blocked, "EnhanceModeButton")))


func test_selected_choices_show_a_tick_and_clicking_again_clears_it() -> void:
	var screen := _make(_at_workshop())
	_button(screen, "AddModeButton").pressed.emit()
	_button(screen, "RedButton").pressed.emit()
	var red := _button(screen, "RedButton")
	assert_eq(red.theme_type_variation, ChoiceState.SELECTED)
	assert_true((red.find_child("TickBadge", true, false) as Control).visible)
	_button(screen, "RedButton").pressed.emit()
	assert_eq(red.theme_type_variation, ChoiceState.NORMAL)
	assert_false((red.find_child("TickBadge", true, false) as Control).visible)


func test_the_run_view_opens_read_only_and_closing_keeps_the_workshop_selection() -> void:
	var run := _at_workshop()
	var screen := _make(run)
	_button(screen, "EnhanceModeButton").pressed.emit()
	_button(screen, "DefenseButton").pressed.emit()
	_bag(screen)[3].pressed.emit()
	var bag_ids: Array = run.bag.map(func(m: PermanentMana) -> int: return m.id)

	_button(screen, "RunViewButton").pressed.emit()
	var dialogs: Array = screen.get_children().filter(func(n: Node) -> bool: return n is DeckDialog)
	assert_eq(dialogs.size(), 1)
	assert_true((dialogs[0] as DeckDialog).is_view_only())
	((dialogs[0] as DeckDialog).find_child("CloseButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame

	assert_eq(screen.get_children().filter(func(n: Node) -> bool: return n is DeckDialog).size(), 0)
	assert_false(_button(screen, "ConfirmButton").disabled)
	assert_eq(run.bag.map(func(m: PermanentMana) -> int: return m.id), bag_ids)
	_button(screen, "ConfirmButton").pressed.emit()
	assert_eq(_enhances, [[run.bag[3].id, ManaEnhancement.DEFENSE]])
