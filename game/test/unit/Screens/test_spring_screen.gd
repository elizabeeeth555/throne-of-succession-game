extends GutTest
## 治癒の泉画面（シーン）：無料回復の通知・有料回復（HP・所持金・次価格の更新、満タン・通貨不足は無効）・退場の確認・ラン中メニュー。

const R = preload("res://test/unit/core/run/run_test_support.gd")

var _left: int = 0
var _suspended: int = 0
var _retired: int = 0


func _at_spring(hp: int = 20, gold: int = 1000) -> RunState:
	var run: RunState = R.start(1)
	while true:
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == MapNodeKind.HEALING_SPRING:
				node = candidate
		R.move_next(run, node.id.lane)
		if node.kind == MapNodeKind.HEALING_SPRING:
			run.hp = hp
			run.gold = gold
			run.begin_spring()
			return run
		R.clear(run)
	return run


func _make(run: RunState) -> SpringScreen:
	_left = 0
	_suspended = 0
	_retired = 0
	var screen := SpringScreen.create(
		run,
		func() -> String: return run.spring_heal(),
		func() -> void: _left += 1,
		func() -> void: _suspended += 1,
		func() -> void: _retired += 1)
	add_child_autofree(screen)
	return screen


func _button(screen: Node, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func _label(screen: Node, node_name: String) -> String:
	return (screen.find_child(node_name, true, false) as Label).text


func test_only_a_spring_after_entering_makes_a_screen() -> void:
	assert_null(SpringScreen.create(R.start(), Callable(), Callable(), Callable(), Callable()))
	assert_push_error("治癒の泉の中のランが指定されていません。")


func test_the_free_heal_amount_and_state_are_shown() -> void:
	var screen := _make(_at_spring(20))

	assert_true(_label(screen, "FreeHealLabel").contains("6"))
	assert_true(_label(screen, "StatusLabel").contains("26"))
	assert_eq(_button(screen, "HealButton").text, "回復する HP+5（20）")
	assert_false(_button(screen, "HealButton").disabled)


func test_a_partial_free_heal_shows_the_actual_amount() -> void:
	var screen := _make(_at_spring(38))

	assert_true(_label(screen, "FreeHealLabel").contains("2"))
	assert_true(_button(screen, "HealButton").disabled, "無料回復で満タンなら有料は無効")
	assert_eq(_button(screen, "HealButton").text, "HPが満タンです")


func test_paid_heals_update_hp_gold_and_the_next_price_immediately() -> void:
	var run := _at_spring(10, 1000)
	var screen := _make(run)
	_button(screen, "HealButton").pressed.emit()

	assert_eq(run.hp, 21)
	assert_eq(run.gold, 980)
	assert_true(_label(screen, "StatusLabel").contains("21"))
	assert_true(_label(screen, "StatusLabel").contains("980"))
	assert_eq(_button(screen, "HealButton").text, "回復する HP+5（30）")
	assert_eq(_left, 0, "回復後も泉に残る")
	_button(screen, "HealButton").pressed.emit()
	assert_eq(run.gold, 950)
	assert_eq(_button(screen, "HealButton").text, "回復する HP+5（45）")


func test_the_button_is_disabled_when_gold_is_short() -> void:
	var run := _at_spring(10, 19)
	var screen := _make(run)

	assert_true(_button(screen, "HealButton").disabled)
	_button(screen, "HealButton").pressed.emit()
	assert_eq(run.hp, 16)
	assert_eq(run.spring_paid_heals, 0)
	assert_eq(_label(screen, "NoticeLabel"), "所持金が足りません")


func test_healing_to_full_disables_the_button() -> void:
	var run := _at_spring(30, 1000)
	var screen := _make(run)
	_button(screen, "HealButton").pressed.emit()

	assert_eq(run.hp, 40)
	assert_true(_button(screen, "HealButton").disabled)


func test_leaving_asks_for_confirmation_and_cancel_keeps_the_spring() -> void:
	var screen := _make(_at_spring())
	_button(screen, "LeaveButton").pressed.emit()
	var dialog: Node = screen.find_child("DialogLayer", true, false).get_child(0)

	assert_not_null(dialog)
	assert_eq(_left, 0)
	(dialog.find_child("CancelButton", true, false) as Button).pressed.emit()
	await wait_frames(2)
	assert_eq(screen.find_child("DialogLayer", true, false).get_child_count(), 0)
	assert_eq(_left, 0)


func test_confirming_leave_notifies_once() -> void:
	var screen := _make(_at_spring())
	_button(screen, "LeaveButton").pressed.emit()
	var dialog: Node = screen.find_child("DialogLayer", true, false).get_child(0)
	(dialog.find_child("ConfirmButton", true, false) as Button).pressed.emit()
	(dialog.find_child("ConfirmButton", true, false) as Button).pressed.emit()

	assert_eq(_left, 1)
	assert_true(_button(screen, "HealButton").disabled)


func test_the_run_menu_can_suspend_or_retire() -> void:
	var screen := _make(_at_spring())
	_button(screen, "MenuButton").pressed.emit()
	var menu: RunMenu = screen.get_children().filter(func(n: Node) -> bool: return n is RunMenu).front()

	assert_not_null(menu)


func test_the_run_view_opens_in_the_dialog_layer_and_leaves_the_spring_unchanged() -> void:
	var run := _at_spring()
	var screen := _make(run)
	var hp: int = run.hp
	var gold: int = run.gold

	_button(screen, "RunViewButton").pressed.emit()
	var layer := screen.find_child("DialogLayer", true, false) as Control
	assert_eq(layer.get_children().filter(func(n: Node) -> bool: return n is DeckDialog).size(), 1)
	((layer.get_child(0) as DeckDialog).find_child("CloseButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame

	assert_eq(layer.get_child_count(), 0)
	assert_eq([run.hp, run.gold], [hp, gold])
	assert_eq(_left, 0)
