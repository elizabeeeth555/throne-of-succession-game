extends GutTest
## 行商人画面（シーン）：商品・価格・選択と再クリック解除・タブ切替で選択解除と在庫保持・購入／強化／リロール／補充・上限での交換とキャンセル・強化済みと通貨不足は実行不可・退店の確認。

const R = preload("res://test/unit/core/run/run_test_support.gd")

var _left: int = 0
var _suspended: int = 0
var _retired: int = 0


func _at_merchant(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	while true:
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == MapNodeKind.MERCHANT:
				node = candidate
		R.move_next(run, node.id.lane)
		if node.kind == MapNodeKind.MERCHANT:
			run.begin_merchant(RewardCatalog.pool())
			run.gold = 1000
			return run
		R.clear(run)
	return run


## 操作はランへ直接伝える（main.gd と同じ形）。
func _make(run: RunState) -> MerchantScreen:
	_left = 0
	_suspended = 0
	_retired = 0
	var pool := RewardCatalog.pool()
	var screen := MerchantScreen.create(
		run,
		func(slot: int, replace_id: int) -> String: return run.merchant_buy(slot, replace_id),
		func(card_id: int) -> String: return run.merchant_upgrade(card_id, pool),
		func() -> String: return run.merchant_reroll(pool),
		func() -> String: return run.merchant_refill(pool),
		func() -> void: _left += 1,
		func() -> void: _suspended += 1,
		func() -> void: _retired += 1)
	add_child_autofree(screen)
	return screen


func _button(screen: Node, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func _cards(screen: Node, holder: String) -> RewardCardButton:
	for child in screen.find_child(holder, true, false).get_children():
		if child is RewardCardButton:
			return child
	return null


func test_only_a_merchant_with_stock_makes_a_screen() -> void:
	assert_null(MerchantScreen.create(R.start(), Callable(), Callable(), Callable(), Callable(), Callable(), Callable(), Callable()))
	assert_push_error("行商人の中のランが指定されていません。")


func test_three_goods_are_shown_with_prices_and_the_goods_tab_is_first() -> void:
	var run := _at_merchant()
	var screen := _make(run)

	assert_eq(screen.current_tab(), MerchantScreen.Tab.GOODS)
	for i in 3:
		var card := _cards(screen, "Holder%d" % i)
		assert_not_null(card)
		assert_eq(card.card_id, run.shop_offer.slots[i])
		assert_eq((screen.find_child("Price%d" % i, true, false) as Label).text, "45")
	assert_true(_button(screen, "ConfirmButton").disabled)
	assert_eq(_button(screen, "RerollButton").text, "リロール（無料）")
	assert_false(_button(screen, "RefillButton").visible)


func test_selecting_toggles_and_buying_needs_a_selection() -> void:
	var run := _at_merchant()
	var screen := _make(run)
	_cards(screen, "Holder0").pressed.emit()
	assert_eq(screen.selected_slot(), 0)
	assert_false(_button(screen, "ConfirmButton").disabled)
	_cards(screen, "Holder0").pressed.emit()
	assert_eq(screen.selected_slot(), -1)
	assert_true(_button(screen, "ConfirmButton").disabled)


func test_buying_spends_gold_empties_the_slot_and_stays_in_the_shop() -> void:
	var run := _at_merchant()
	var screen := _make(run)
	var bought: String = run.shop_offer.slots[2]
	_cards(screen, "Holder2").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()

	assert_eq(run.gold, 955)
	assert_eq(run.reserve[0].card, bought)
	assert_null(_cards(screen, "Holder2"))
	assert_true((screen.find_child("Empty2", true, false) as Label).visible)
	assert_eq((screen.find_child("Empty2", true, false) as Label).text, "購入済み")
	assert_eq(screen.selected_slot(), -1)
	assert_eq(_left, 0, "購入後も店内に残る")
	assert_true((screen.find_child("StatusLabel", true, false) as Label).text.contains("955"))


func test_insufficient_gold_blocks_buying_and_upgrading() -> void:
	var run := _at_merchant()
	run.gold = 30
	var screen := _make(run)
	_cards(screen, "Holder0").pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled)
	_button(screen, "UpgradeTabButton").pressed.emit()
	var first_id: int = run.deck[0].id
	(screen.find_child("DeckRow", true, false).get_child(0) as Button).pressed.emit()
	assert_eq(screen.selected_card(), first_id)
	assert_true(_button(screen, "ConfirmButton").disabled)


func test_switching_tabs_clears_the_selection_and_keeps_the_stock() -> void:
	var run := _at_merchant()
	var screen := _make(run)
	var stock: Array = run.shop_offer.slots.duplicate()
	_cards(screen, "Holder1").pressed.emit()
	_button(screen, "UpgradeTabButton").pressed.emit()

	assert_eq(screen.current_tab(), MerchantScreen.Tab.UPGRADE)
	assert_eq(screen.selected_slot(), -1)
	assert_true(screen.find_child("UpgradePanel", true, false).visible)
	assert_false(screen.find_child("GoodsPanel", true, false).visible)
	assert_false(_button(screen, "RerollButton").visible)
	_button(screen, "GoodsTabButton").pressed.emit()
	assert_eq(run.shop_offer.slots, stock)
	assert_eq(_cards(screen, "Holder1").card_id, stock[1])
	assert_true(_button(screen, "ConfirmButton").disabled)


func test_upgrading_marks_the_card_and_a_second_upgrade_is_not_possible() -> void:
	var run := _at_merchant()
	var screen := _make(run)
	_button(screen, "UpgradeTabButton").pressed.emit()
	var deck_row: Node = screen.find_child("DeckRow", true, false)
	assert_eq(deck_row.get_child_count(), 5)
	(deck_row.get_child(0) as Button).pressed.emit()
	assert_eq(_button(screen, "ConfirmButton").text, "強化する（35）")
	_button(screen, "ConfirmButton").pressed.emit()

	assert_true(run.deck[0].is_upgraded)
	assert_eq(run.gold, 965)
	assert_eq(deck_row.get_child_count(), 5)
	assert_eq(_left, 0)
	(deck_row.get_child(0) as Button).pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled, "強化済みは実行不可")


func test_rerolling_is_immediate_and_the_price_rises() -> void:
	var run := _at_merchant()
	var screen := _make(run)
	_button(screen, "RerollButton").pressed.emit()
	assert_eq(run.gold, 1000)
	assert_eq(_button(screen, "RerollButton").text, "リロール（10）")
	_button(screen, "RerollButton").pressed.emit()
	assert_eq(run.gold, 990)
	assert_eq(_button(screen, "RerollButton").text, "リロール（15）")
	for i in 3:
		assert_eq(_cards(screen, "Holder%d" % i).card_id, run.shop_offer.slots[i], "画面は新しい在庫を表示する")


func test_the_refill_appears_only_when_all_are_bought() -> void:
	var run := _at_merchant()
	var screen := _make(run)
	for i in 3:
		_cards(screen, "Holder%d" % i).pressed.emit()
		_button(screen, "ConfirmButton").pressed.emit()
	assert_true(_button(screen, "RefillButton").visible)
	assert_true(_button(screen, "RerollButton").disabled)
	assert_eq(run.gold, 1000 - 135)
	_button(screen, "RefillButton").pressed.emit()
	assert_eq(run.gold, 1000 - 145)
	assert_false(_button(screen, "RefillButton").visible)
	assert_not_null(_cards(screen, "Holder0"))


func test_at_nine_cards_buying_opens_the_exchange_and_cancelling_changes_nothing() -> void:
	var run := _at_merchant()
	while run.card_count() < 9:
		if run.shop_offer.is_sold_out():
			run.merchant_refill(RewardCatalog.pool())
		run.merchant_buy(run.shop_offer.open_slots()[0])
	if run.shop_offer.is_sold_out():
		run.merchant_refill(RewardCatalog.pool())
	var screen := _make(run)
	var slot: int = run.shop_offer.open_slots()[0]
	var gold: int = run.gold
	var stock: Array = run.shop_offer.slots.duplicate()
	_cards(screen, "Holder%d" % slot).pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()

	var dialog := screen.find_child("DialogLayer", true, false).get_child(0) as ExchangeDialog
	assert_not_null(dialog)
	dialog.cancelled.emit()
	assert_eq(screen.find_child("DialogLayer", true, false).get_child_count(), 0)
	assert_eq(run.gold, gold)
	assert_eq(run.shop_offer.slots, stock)
	assert_eq(run.card_count(), 9)
	assert_eq(screen.selected_slot(), slot, "選択は保たれる")

	_button(screen, "ConfirmButton").pressed.emit()
	dialog = screen.find_child("DialogLayer", true, false).get_child(0) as ExchangeDialog
	var target: int = run.deck[0].id
	dialog.confirmed.emit(target)
	assert_eq(run.gold, gold - 45)
	assert_eq(run.card_count(), 9)
	assert_eq(run.deck[0].card, stock[slot])
	assert_null(_cards(screen, "Holder%d" % slot))


func test_leaving_asks_first_and_only_confirming_leaves_once() -> void:
	var run := _at_merchant()
	var screen := _make(run)
	_button(screen, "LeaveButton").pressed.emit()
	var dialog := screen.find_child("DialogLayer", true, false).get_child(0) as LeaveShopDialog
	assert_not_null(dialog)
	assert_eq((dialog.find_child("HeadingLabel", true, false) as Label).text, "行商人から離れますか？")
	assert_eq((dialog.find_child("MessageLabel", true, false) as Label).text, "退店すると、この行商人には戻れません。")
	(dialog.find_child("CancelButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(_left, 0)
	assert_eq(screen.find_child("DialogLayer", true, false).get_child_count(), 0)

	_button(screen, "LeaveButton").pressed.emit()
	dialog = screen.find_child("DialogLayer", true, false).get_child(0) as LeaveShopDialog
	var confirm := dialog.find_child("ConfirmButton", true, false) as Button
	confirm.pressed.emit()
	confirm.pressed.emit()
	assert_eq(_left, 1)
	assert_true(_button(screen, "ConfirmButton").disabled)


func test_the_run_menu_can_suspend_or_retire() -> void:
	var screen := _make(_at_merchant())
	_button(screen, "MenuButton").pressed.emit()
	assert_not_null(screen.get_children().filter(func(n: Node) -> bool: return n is RunMenu).front())
