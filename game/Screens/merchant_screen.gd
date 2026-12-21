class_name MerchantScreen
extends Control
## 行商人（M4-SHOP-001）：商品3枠の購入・リロール・補充、所持カードの強化、退店。見た目と配置は MerchantScreen.tscn、ここは状態の反映と入力だけ。
## 2つのタブ（商品／強化）。タブを切り替えると選択を解除し、在庫は保つ。購入・強化は「選択して確定」（追加確認なし）、リロール・補充は押した時点で即時。
## 購入・強化・リロール・補充は店内に残り、操作はランへ伝える関数（成功なら空文字、失敗なら理由を返す）が行い、画面はランの状態から自分で表示を更新する
## （画面は出し直さない）。上限（9枚）での購入は交換ダイアログ（ExchangeDialog）で手放す1枚を選び、キャンセルでは在庫・通貨・選択を変えない。
## 通常退店だけ確認ダイアログを出す。店内は保存しない（中断すると、このマスに入る前の保存地点から再開する）。

const SCENE_PATH: String = "res://Screens/MerchantScreen.tscn"

enum Tab { GOODS, UPGRADE }

const _GOODS_HINT: String = "カードを1枚選んで購入できます（購入すると控えに入ります）"
const _UPGRADE_HINT: String = "強化するカードを1枚選んでください（1枚につき1回）"
const _SOLD_TEXT: String = "購入済み"
const _NO_STOCK_TEXT: String = "商品なし"

var _run: RunState = null
var _on_buy: Callable = Callable()
var _on_upgrade: Callable = Callable()
var _on_reroll: Callable = Callable()
var _on_refill: Callable = Callable()
var _on_leave: Callable = Callable()
var _suspend: Callable = Callable()
var _retire: Callable = Callable()
var _tab: int = Tab.GOODS
## 選択中の商品の枠。未選択は -1。
var _selected_slot: int = -1
## 選択中の強化対象の個体ID。未選択は 0。
var _selected_card: int = 0
var _acted: bool = false
var _menu: RunMenu = null
var _exchange: ExchangeDialog = null
var _leave_dialog: LeaveShopDialog = null
## 枠ごとの商品の部品と、いま出している種類ID（部品がなければ null・空文字）。
var _slot_buttons: Array[RewardCardButton] = [null, null, null]
var _slot_cards: Array[String] = ["", "", ""]
## 個体ID → 強化の一覧の部品。強化の有無が変わった個体は作り直す。
var _owned_buttons: Dictionary = {}
var _owned_upgraded: Dictionary = {}

@onready var _status_label: Label = %StatusLabel
@onready var _goods_tab_button: Button = %GoodsTabButton
@onready var _upgrade_tab_button: Button = %UpgradeTabButton
@onready var _hint_label: Label = %HintLabel
@onready var _goods_panel: Control = %GoodsPanel
@onready var _holders: Array[Control] = [%Holder0, %Holder1, %Holder2]
@onready var _empties: Array[Label] = [%Empty0, %Empty1, %Empty2]
@onready var _prices: Array[Label] = [%Price0, %Price1, %Price2]
@onready var _upgrade_panel: Control = %UpgradePanel
@onready var _deck_row: HBoxContainer = %DeckRow
@onready var _reserve_row: HBoxContainer = %ReserveRow
@onready var _notice_label: Label = %NoticeLabel
@onready var _reroll_button: Button = %RerollButton
@onready var _refill_button: Button = %RefillButton
@onready var _confirm_button: Button = %ConfirmButton
@onready var _leave_button: Button = %LeaveButton
@onready var _menu_button: Button = %MenuButton
@onready var _run_view_button: RunViewButton = %RunViewButton
@onready var _dialog_layer: Control = %DialogLayer


## run は行商人の中（begin_merchant 済み）のラン。on_buy は（枠, 交換で手放すカードの個体ID。交換なしは0）、on_upgrade は（カードの個体ID）、
## on_reroll・on_refill は引数なしで、ランへ操作を伝えて失敗の理由（成功なら空文字）を返す。on_leave は退店が確定したときに1回だけ呼ぶ（マップへ戻るのは呼び出し側）。
## suspend・retire はラン中メニューで中断・リタイアを確定したときに呼ぶ。行商人の中でなければ push_error して null。
static func create(run: RunState, on_buy: Callable, on_upgrade: Callable, on_reroll: Callable, on_refill: Callable, on_leave: Callable,
		suspend: Callable, retire: Callable) -> MerchantScreen:
	if run == null or not run.is_merchant() or run.shop_offer == null:
		push_error("行商人の中のランが指定されていません。")
		return null
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as MerchantScreen
	screen._run = run
	screen._on_buy = on_buy
	screen._on_upgrade = on_upgrade
	screen._on_reroll = on_reroll
	screen._on_refill = on_refill
	screen._on_leave = on_leave
	screen._suspend = suspend
	screen._retire = retire
	return screen


func _ready() -> void:
	_goods_tab_button.pressed.connect(_show_tab.bind(Tab.GOODS))
	_upgrade_tab_button.pressed.connect(_show_tab.bind(Tab.UPGRADE))
	_confirm_button.pressed.connect(_confirm)
	_reroll_button.pressed.connect(_reroll)
	_refill_button.pressed.connect(_refill)
	_leave_button.pressed.connect(_open_leave)
	_menu_button.pressed.connect(_open_menu)
	_run_view_button.setup(_run, _dialog_layer)
	if _run.is_kings_gate():
		_leave_button.text = "王門へ戻る"
	_refresh()


## 表示中のタブ（Tab）。
func current_tab() -> int:
	return _tab


## 選択中の商品の枠（未選択は -1）と強化対象の個体ID（未選択は 0）。
func selected_slot() -> int:
	return _selected_slot


func selected_card() -> int:
	return _selected_card


func _show_tab(tab: int) -> void:
	if _acted or _blocked() or tab == _tab:
		return
	_tab = tab
	_selected_slot = -1
	_selected_card = 0
	_notice_label.text = ""
	_refresh()


func _blocked() -> bool:
	return _exchange != null or _leave_dialog != null or _menu != null


func _select_slot(slot: int) -> void:
	if _acted or _blocked():
		return
	_selected_slot = -1 if _selected_slot == slot else slot
	_notice_label.text = ""
	_refresh()


func _select_card(card_id: int) -> void:
	if _acted or _blocked():
		return
	_selected_card = 0 if _selected_card == card_id else card_id
	_notice_label.text = ""
	_refresh()


func _refresh() -> void:
	var offer := _run.shop_offer
	var on_goods: bool = _tab == Tab.GOODS
	_goods_panel.visible = on_goods
	_upgrade_panel.visible = not on_goods
	_hint_label.text = _GOODS_HINT if on_goods else _UPGRADE_HINT
	_status_label.text = "所持金 %d　　所持カード %d / %d" % [_run.gold, _run.card_count(), RewardRules.MAX_CARDS]
	_mark(_goods_tab_button, on_goods)
	_mark(_upgrade_tab_button, not on_goods)
	_reroll_button.visible = on_goods
	_refill_button.visible = on_goods and offer.is_sold_out()
	_reroll_button.disabled = _acted or offer.is_sold_out() or _run.gold < _run.next_reroll_price()
	_reroll_button.text = "リロール（無料）" if _run.next_reroll_price() == 0 else "リロール（%d）" % _run.next_reroll_price()
	_refill_button.disabled = _acted or _run.gold < ShopRules.REFILL_PRICE
	_refill_button.text = "補充（%d）" % ShopRules.REFILL_PRICE
	_leave_button.disabled = _acted
	_sync_goods()
	_sync_owned()
	_update_confirm()


## タブの選択は金枠だけ（✓は選んで確定する項目に付ける）。見た目は画面共通の ChoiceState。
func _mark(button: Button, selected: bool) -> void:
	ChoiceState.apply(button, selected, true, false)


## 商品の枠を、いまの在庫に合わせる（種類IDが変わった枠だけ部品を作り直す）。
func _sync_goods() -> void:
	var offer := _run.shop_offer
	for i in ShopRules.SLOTS:
		var card_name: String = offer.slots[i]
		if _slot_cards[i] != card_name:
			if _slot_buttons[i] != null:
				_holders[i].remove_child(_slot_buttons[i])
				_slot_buttons[i].queue_free()
				_slot_buttons[i] = null
			_slot_cards[i] = card_name
			if card_name != "":
				var button := RewardCardButton.create(CardInstance.new(i + 1, CardCatalog.get_definition(card_name), false))
				button.pressed.connect(_select_slot.bind(i))
				_holders[i].add_child(button)
				_slot_buttons[i] = button
		var has_card: bool = card_name != ""
		_empties[i].visible = not has_card
		_empties[i].text = _SOLD_TEXT if offer.purchased[i] else _NO_STOCK_TEXT
		_prices[i].text = "%d" % ShopRules.BUY_PRICE if has_card else ""
		if _slot_buttons[i] != null:
			_slot_buttons[i].set_selected(i == _selected_slot)


## 強化の一覧を、いまの所持カードに合わせる（個体IDで使い回し、強化の有無が変わった個体や、交換で手放した個体だけ入れ替える）。
func _sync_owned() -> void:
	var current: Dictionary = {}
	for card in _run.deck + _run.reserve:
		current[card.id] = card
	for id in _owned_buttons.keys():
		if not current.has(id) or _owned_upgraded[id] != current[id].is_upgraded:
			var stale: RewardCardButton = _owned_buttons[id]
			stale.get_parent().remove_child(stale)
			stale.queue_free()
			_owned_buttons.erase(id)
			_owned_upgraded.erase(id)
	_sync_row(_deck_row, _run.deck)
	_sync_row(_reserve_row, _run.reserve)
	if _selected_card != 0 and not current.has(_selected_card):
		_selected_card = 0
	for id in _owned_buttons:
		(_owned_buttons[id] as RewardCardButton).set_selected(id == _selected_card)


func _sync_row(row: HBoxContainer, cards: Array[RunCard]) -> void:
	for i in cards.size():
		var card: RunCard = cards[i]
		var button: RewardCardButton = _owned_buttons.get(card.id)
		if button == null:
			button = RewardCardButton.create_owned(CardInstance.new(card.id, CardCatalog.get_definition(card.card), card.is_upgraded))
			button.pressed.connect(_select_card.bind(card.id))
			_owned_buttons[card.id] = button
			_owned_upgraded[card.id] = card.is_upgraded
			row.add_child(button)
		row.move_child(button, i)


## 確定ボタンの文言と有効・無効（強化済み・通貨不足・未選択は実行不可。理由はヒントの下に出す）。
func _update_confirm() -> void:
	var enabled: bool = false
	var text: String = ""
	if _tab == Tab.GOODS:
		text = "購入する（%d）" % ShopRules.BUY_PRICE
		enabled = _selected_slot >= 0 and _run.shop_offer.slots[_selected_slot] != "" and _run.gold >= ShopRules.BUY_PRICE
		if _selected_slot >= 0 and _run.gold < ShopRules.BUY_PRICE:
			_notice_label.text = "所持金が足りません"
	else:
		text = "強化する"
		if _selected_card != 0:
			var found: Array = _run.deck.filter(func(c: RunCard) -> bool: return c.id == _selected_card) \
				+ _run.reserve.filter(func(c: RunCard) -> bool: return c.id == _selected_card)
			var price: int = _run.upgrade_price(_selected_card, RewardCatalog.pool())
			text = "強化する（%d）" % price
			if (found[0] as RunCard).is_upgraded:
				_notice_label.text = "強化済みのカードです"
			elif _run.gold < price:
				_notice_label.text = "所持金が足りません"
			else:
				enabled = true
	_confirm_button.text = text
	_confirm_button.disabled = _acted or not enabled


func _confirm() -> void:
	if _acted or _confirm_button.disabled or _blocked():
		return
	if _tab == Tab.UPGRADE:
		_finish(_on_upgrade.call(_selected_card), "強化しました")
		return
	if not _run.needs_exchange():
		_buy(0)
		return
	var gain: CardDefinition = CardCatalog.get_definition(_run.shop_offer.slots[_selected_slot])
	_exchange = ExchangeDialog.create(gain.name, _run.deck, _run.reserve)
	_exchange.confirmed.connect(_buy)
	_exchange.cancelled.connect(_close_exchange)
	_dialog_layer.add_child(_exchange)


## 購入を確定する（交換があれば手放すカードの個体ID。交換なしは0）。
func _buy(replace_card_id: int) -> void:
	var slot: int = _selected_slot
	var result: String = _on_buy.call(slot, replace_card_id)
	_close_exchange()
	_finish(result, "購入しました")


## 交換のキャンセル：ダイアログを閉じるだけで、在庫・通貨・選択はそのまま。
func _close_exchange() -> void:
	if _exchange == null:
		return
	_dialog_layer.remove_child(_exchange)
	_exchange.queue_free()
	_exchange = null


func _reroll() -> void:
	if _acted or _reroll_button.disabled or _blocked():
		return
	_finish(_on_reroll.call(), "リロールしました")


func _refill() -> void:
	if _acted or _refill_button.disabled or _blocked():
		return
	_finish(_on_refill.call(), "商品を補充しました")


## 操作の結果を反映する。成功なら選択を解除して店内に残り、失敗なら理由を出す（選択は保つ）。
func _finish(error: String, done_text: String) -> void:
	if error != "":
		_notice_label.text = error
		_refresh()
		return
	_selected_slot = -1
	_selected_card = 0
	_notice_label.text = done_text
	_refresh()


func _open_leave() -> void:
	if _acted or _blocked():
		return
	# 王門の支度場（M4-SHOP-003）では、王門へ戻るのに退店の確認を出さない。
	if _run.is_kings_gate():
		_leave()
		return
	_leave_dialog = LeaveShopDialog.create()
	_leave_dialog.confirmed.connect(_leave)
	_leave_dialog.tree_exited.connect(_on_leave_dialog_closed)
	_dialog_layer.add_child(_leave_dialog)


func _on_leave_dialog_closed() -> void:
	_leave_dialog = null


func _leave() -> void:
	if _acted:
		return
	_acted = true
	_refresh()
	_on_leave.call()


func _open_menu() -> void:
	if _acted or _blocked():
		return
	_menu = RunMenu.create(_close_menu, func() -> void: _leave_run(_suspend), func() -> void: _leave_run(_retire))
	add_child(_menu)


func _leave_run(action: Callable) -> void:
	if _acted:
		return
	_acted = true
	action.call()


func _close_menu() -> void:
	if _menu == null:
		return
	remove_child(_menu)
	_menu.queue_free()
	_menu = null
