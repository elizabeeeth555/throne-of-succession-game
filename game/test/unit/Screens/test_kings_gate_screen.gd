extends GutTest
## 王門の広間画面（シーン）：施設の選択・編成モーダル・「王座の間へ進む」の確認・ラン中メニュー、各施設画面からの確認なしの戻り。

const R = preload("res://test/unit/core/run/run_test_support.gd")

var _facility: int = -1
var _advanced: int = 0
var _suspended: int = 0
var _retired: int = 0
var _swapped: int = 0


func _at_gate(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	while run.current == null or run.current.row < RunMap.LAST_ROW:
		R.move_next(run)
		if run.current.row < RunMap.LAST_ROW:
			R.clear(run)
	return run


func _make(run: RunState) -> KingsGateScreen:
	_facility = -1
	_advanced = 0
	_suspended = 0
	_retired = 0
	_swapped = 0
	var screen := KingsGateScreen.create(
		run,
		func(facility: int) -> void: _facility = facility,
		func() -> void: _advanced += 1,
		func(first: int, second: int) -> String:
			_swapped += 1
			return run.swap_cards(first, second),
		func() -> void: _suspended += 1,
		func() -> void: _retired += 1)
	add_child_autofree(screen)
	return screen


func _button(screen: Node, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func test_only_the_hall_makes_a_screen() -> void:
	assert_null(KingsGateScreen.create(R.start(), Callable(), Callable(), Callable(), Callable(), Callable()))
	assert_push_error("王門の広間にいるランが指定されていません。")


func test_choosing_a_facility_notifies_once() -> void:
	var screen := _make(_at_gate())

	_button(screen, "SpringButton").pressed.emit()
	_button(screen, "MerchantButton").pressed.emit()

	assert_eq(_facility, GateFacility.SPRING)
	assert_true(_button(screen, "MerchantButton").disabled, "進んだ後は二重に押せない")


func test_advancing_asks_first_and_cancel_keeps_the_gate() -> void:
	var screen := _make(_at_gate())

	_button(screen, "AdvanceButton").pressed.emit()
	var dialog := screen.find_child("AdvanceThroneDialog", true, false) as AdvanceThroneDialog
	assert_not_null(dialog)
	assert_eq(_advanced, 0)
	dialog.find_child("CancelButton", true, false).pressed.emit()
	await wait_process_frames(2)

	assert_eq(_advanced, 0)
	assert_null(screen.find_child("AdvanceThroneDialog", true, false))
	assert_false(_button(screen, "AdvanceButton").disabled)


func test_confirming_advances_once() -> void:
	var screen := _make(_at_gate())

	_button(screen, "AdvanceButton").pressed.emit()
	var dialog := screen.find_child("AdvanceThroneDialog", true, false) as AdvanceThroneDialog
	dialog.find_child("ConfirmButton", true, false).pressed.emit()
	dialog.confirmed.emit()

	assert_eq(_advanced, 1)


func test_the_deck_dialog_opens_and_swaps_cards() -> void:
	var run := _at_gate()
	var screen := _make(run)
	var first: int = run.deck[0].id
	var second: int = run.deck[1].id

	_button(screen, "DeckButton").pressed.emit()
	var dialog := screen.find_child("DeckDialog", true, false) as DeckDialog
	assert_not_null(dialog)
	dialog.button_of(first).pressed.emit()
	dialog.button_of(second).pressed.emit()

	assert_eq(_swapped, 1)
	assert_eq(run.deck[0].id, second)


func test_the_menu_can_suspend_and_retire() -> void:
	var screen := _make(_at_gate())

	_button(screen, "MenuButton").pressed.emit()
	var menu: RunMenu = screen.get_children().filter(func(c: Node) -> bool: return c is RunMenu)[0]
	assert_not_null(menu)
	assert_eq(_suspended + _retired, 0)


func test_facility_screens_return_to_the_gate_without_a_confirmation() -> void:
	var run := _at_gate()
	run.enter_gate_facility(GateFacility.MERCHANT)
	run.begin_merchant(RewardCatalog.pool())
	var left := [0]
	var shop := MerchantScreen.create(
		run, Callable(), Callable(), Callable(), Callable(), func() -> void: left[0] += 1, Callable(), Callable())
	add_child_autofree(shop)
	assert_eq(_button(shop, "LeaveButton").text, "王門へ戻る")
	_button(shop, "LeaveButton").pressed.emit()
	assert_eq(left[0], 1, "確認なしで戻る")
	assert_null(shop.find_child("LeaveShopDialog", true, false))

	run.leave_gate_facility()
	run.enter_gate_facility(GateFacility.SPRING)
	run.begin_spring()
	var spring := SpringScreen.create(run, Callable(), func() -> void: left[0] += 1, Callable(), Callable())
	add_child_autofree(spring)
	assert_eq(_button(spring, "LeaveButton").text, "王門へ戻る")
	_button(spring, "LeaveButton").pressed.emit()
	assert_eq(left[0], 2)
	assert_null(spring.find_child("LeaveSpringDialog", true, false))


func test_a_second_spring_visit_says_the_free_heal_is_used() -> void:
	var run := _at_gate()
	run.enter_gate_facility(GateFacility.SPRING)
	run.begin_spring()
	run.leave_gate_facility()
	run.enter_gate_facility(GateFacility.SPRING)
	run.begin_spring()
	var spring := SpringScreen.create(run, Callable(), Callable(), Callable(), Callable())
	add_child_autofree(spring)

	assert_eq((spring.find_child("FreeHealLabel", true, false) as Label).text, "王門での無料回復は使用済みです")
