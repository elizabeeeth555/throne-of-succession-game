class_name KingsGateScreen
extends Control
## 王門の支度場（M4-SHOP-003）の広間：行商人・治癒の泉・編成を何度でも選べ、「王座の間へ進む」から確認を経て王戦へ進む。
## 見た目と配置は KingsGateScreen.tscn、ここは状態の反映と入力だけ。
## 行商人・泉は既存の画面（MerchantScreen・SpringScreen）へ移り、各画面から王門へ戻るときは退出の確認がない。
## 商品・購入済み枠・泉の無料回復の記録は、王門にいる間ランが保持する（この画面では持たない）。
## 編成は編成モーダル（DeckDialog）を開く。入れ替えはその場で反映し、この画面は出し直さない。
## 王門の中は保存しない（中断すると、王門に入る前の保存地点から再開する）。

const SCENE_PATH: String = "res://Screens/KingsGateScreen.tscn"

var _run: RunState = null
var _on_facility: Callable = Callable()
var _on_advance: Callable = Callable()
var _swap_cards: Callable = Callable()
var _suspend: Callable = Callable()
var _retire: Callable = Callable()
var _acted: bool = false
var _menu: RunMenu = null
var _deck_dialog: DeckDialog = null
var _advance_dialog: AdvanceThroneDialog = null

@onready var _status_label: Label = %StatusLabel
@onready var _merchant_button: Button = %MerchantButton
@onready var _spring_button: Button = %SpringButton
@onready var _deck_button: Button = %DeckButton
@onready var _advance_button: Button = %AdvanceButton
@onready var _menu_button: Button = %MenuButton
@onready var _run_view_button: RunViewButton = %RunViewButton
@onready var _dialog_layer: Control = %DialogLayer


## run は王門の広間にいるラン。on_facility は施設（GateFacility.MERCHANT か SPRING）を選んだときに呼ぶ。
## on_advance は「王座の間へ進む」の確認が確定したときに1回だけ呼ぶ（王戦へ入るのは呼び出し側）。
## swap_cards は編成で2枚の個体ID（first_id, second_id）を入れ替えるときに呼び、失敗の理由（成功なら空文字）を返す。
## suspend・retire はラン中メニューで中断・リタイアを確定したときに呼ぶ。王門の広間でなければ push_error して null。
static func create(run: RunState, on_facility: Callable, on_advance: Callable, swap_cards: Callable, suspend: Callable, retire: Callable) -> KingsGateScreen:
	if run == null or not run.is_gate_hall():
		push_error("王門の広間にいるランが指定されていません。")
		return null
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as KingsGateScreen
	screen._run = run
	screen._on_facility = on_facility
	screen._on_advance = on_advance
	screen._swap_cards = swap_cards
	screen._suspend = suspend
	screen._retire = retire
	return screen


func _ready() -> void:
	_merchant_button.pressed.connect(_enter_facility.bind(GateFacility.MERCHANT))
	_spring_button.pressed.connect(_enter_facility.bind(GateFacility.SPRING))
	_deck_button.pressed.connect(_open_deck)
	_advance_button.pressed.connect(_open_advance)
	_menu_button.pressed.connect(_open_menu)
	_run_view_button.setup(_run, _dialog_layer)
	_refresh()


func _blocked() -> bool:
	return _deck_dialog != null or _advance_dialog != null or _menu != null


func _refresh() -> void:
	_status_label.text = "HP %d / %d　　所持金 %d" % [_run.hp, RunState.MAX_HP, _run.gold]
	for button in [_merchant_button, _spring_button, _deck_button, _advance_button]:
		button.disabled = _acted


func _enter_facility(facility: int) -> void:
	if _acted or _blocked():
		return
	_acted = true
	_refresh()
	_on_facility.call(facility)


func _open_deck() -> void:
	if _acted or _blocked():
		return
	_deck_dialog = DeckDialog.create(_run, _swap_and_refresh)
	_deck_dialog.closed.connect(_close_deck)
	_dialog_layer.add_child(_deck_dialog)


func _close_deck() -> void:
	if _deck_dialog == null:
		return
	_dialog_layer.remove_child(_deck_dialog)
	_deck_dialog.queue_free()
	_deck_dialog = null


func _swap_and_refresh(first_id: int, second_id: int) -> String:
	var error: String = _swap_cards.call(first_id, second_id)
	if error.is_empty():
		_refresh()
	return error


func _open_advance() -> void:
	if _acted or _blocked():
		return
	_advance_dialog = AdvanceThroneDialog.create()
	_advance_dialog.confirmed.connect(_advance)
	_advance_dialog.tree_exited.connect(_on_advance_dialog_closed)
	_dialog_layer.add_child(_advance_dialog)


func _on_advance_dialog_closed() -> void:
	_advance_dialog = null


func _advance() -> void:
	if _acted:
		return
	_acted = true
	_refresh()
	_on_advance.call()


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
