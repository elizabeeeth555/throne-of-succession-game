class_name SpringScreen
extends Control
## 治癒の泉（M4-SHOP-002）：入場時の無料回復（HP+6）の結果を短く表示し、有料回復（HP+5）を何度でも行える。
## 見た目と配置は SpringScreen.tscn、ここは状態の反映と入力だけ。
## 無料回復は入場時にランが一度だけ自動で行い（begin_spring）、実際に回復した量を非モーダルの文言で出す。
## 有料回復は押した時点で即時に実行され、HP・所持金・次の価格を更新して泉に残る。満タン・通貨不足のときは押せない。
## 通常退場だけ確認ダイアログを出す。泉の中は保存しない（中断すると、このマスに入る前の保存地点から再開する）。

const SCENE_PATH: String = "res://Screens/SpringScreen.tscn"

const _HINT: String = "有料回復は何度でも行えます（HP+%d）"

var _run: RunState = null
var _on_heal: Callable = Callable()
var _on_leave: Callable = Callable()
var _suspend: Callable = Callable()
var _retire: Callable = Callable()
var _acted: bool = false
var _menu: RunMenu = null
var _leave_dialog: LeaveSpringDialog = null

@onready var _status_label: Label = %StatusLabel
@onready var _free_heal_label: Label = %FreeHealLabel
@onready var _hint_label: Label = %HintLabel
@onready var _notice_label: Label = %NoticeLabel
@onready var _heal_button: Button = %HealButton
@onready var _leave_button: Button = %LeaveButton
@onready var _menu_button: Button = %MenuButton
@onready var _run_view_button: RunViewButton = %RunViewButton
@onready var _dialog_layer: Control = %DialogLayer


## run は治癒の泉の中（begin_spring 済み）のラン。on_heal は引数なしで、ランへ有料回復を伝えて失敗の理由（成功なら空文字）を返す。
## on_leave は退場が確定したときに1回だけ呼ぶ（マップへ戻るのは呼び出し側）。suspend・retire はラン中メニューで中断・リタイアを確定したときに呼ぶ。
## 治癒の泉の中でなければ push_error して null。
static func create(run: RunState, on_heal: Callable, on_leave: Callable, suspend: Callable, retire: Callable) -> SpringScreen:
	if run == null or not run.is_spring() or run.spring_free_healed < 0:
		push_error("治癒の泉の中のランが指定されていません。")
		return null
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as SpringScreen
	screen._run = run
	screen._on_heal = on_heal
	screen._on_leave = on_leave
	screen._suspend = suspend
	screen._retire = retire
	return screen


func _ready() -> void:
	_heal_button.pressed.connect(_heal)
	_leave_button.pressed.connect(_open_leave)
	_menu_button.pressed.connect(_open_menu)
	_run_view_button.setup(_run, _dialog_layer)
	if _run.is_kings_gate():
		_leave_button.text = "王門へ戻る"
	_free_heal_label.text = _free_heal_text()
	_hint_label.text = _HINT % SpringRules.PAID_HEAL
	_refresh()


func _free_heal_text() -> String:
	if _run.spring_revisited:
		return "王門での無料回復は使用済みです"
	var healed: int = _run.spring_free_healed
	if healed <= 0:
		return "HPが満タンのため、無料回復はありませんでした"
	return "泉の力でHPが%d回復しました" % healed


func _blocked() -> bool:
	return _leave_dialog != null or _menu != null


func _refresh() -> void:
	var full: bool = _run.hp >= RunState.MAX_HP
	var price: int = _run.next_spring_price()
	_status_label.text = "HP %d / %d　　所持金 %d" % [_run.hp, RunState.MAX_HP, _run.gold]
	_heal_button.text = "HPが満タンです" if full else "回復する HP+%d（%d）" % [SpringRules.PAID_HEAL, price]
	_heal_button.disabled = _acted or full or _run.gold < price
	_leave_button.disabled = _acted
	if not full and _run.gold < price and _notice_label.text == "":
		_notice_label.text = "所持金が足りません"


func _heal() -> void:
	if _acted or _heal_button.disabled or _blocked():
		return
	var healed_from: int = _run.hp
	var error: String = _on_heal.call()
	_notice_label.text = ""
	if error != "":
		_notice_label.text = error
	else:
		_notice_label.text = "HPが%d回復しました" % (_run.hp - healed_from)
	_refresh()


func _open_leave() -> void:
	if _acted or _blocked():
		return
	# 王門の支度場（M4-SHOP-003）では、王門へ戻るのに退場の確認を出さない。
	if _run.is_kings_gate():
		_leave()
		return
	_leave_dialog = LeaveSpringDialog.create()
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
