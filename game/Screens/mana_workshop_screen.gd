class_name ManaWorkshopScreen
extends Control
## マナ工房（M4-MANA-001）：1訪問につき無料1改造（見送り不可）。赤青黄から1個を恒久袋へ追加するか、未強化のマナ1個に攻撃／防御強化を付ける。
## 見た目と配置は ManaWorkshopScreen.tscn、ここは状態の反映と入力だけ。
## 確定前は方式（追加／強化）を選び直せる（方式を変えると、もう一方の選択は解除する）。強化は対象と強化の種類を順序自由に選び、再クリックで解除する。
## 合法な選択（追加は色、強化は対象と種類）が揃うと確定でき、短い完了表示の後で呼び出し側へ通知する。ランへの反映（次の戦闘から有効）は呼び出し側が行う。
## 未強化のマナがなければ強化は選べない。報酬選択と同じく保存しないので、中断するとこのマスに入る前から再開する。

const SCENE_PATH: String = "res://Screens/ManaWorkshopScreen.tscn"
## 完了表示を出してから通知するまでの秒数（既定）。
const DEFAULT_DONE_SECONDS: float = 0.8

enum Mode { NONE, ADD, ENHANCE }

const _HINT: String = "無料で1回だけ改造できます（見送れません）。方式を選んでください"
const _NO_TARGET: String = "強化できるマナがありません"
const _DONE: String = "改造しました。次の戦闘から反映されます"

var _run: RunState = null
var _on_add: Callable = Callable()
var _on_enhance: Callable = Callable()
var _suspend: Callable = Callable()
var _retire: Callable = Callable()
var _done_seconds: float = DEFAULT_DONE_SECONDS
var _mode: int = Mode.NONE
var _add_color: int = -1
var _target_id: int = 0
var _enhancement: int = ManaEnhancement.NONE
var _acted: bool = false
var _menu: RunMenu = null
## 恒久袋の順に並べたマナの部品（袋は画面の間変わらないので、最初に1回だけ作る）。
var _bag_buttons: Array[ManaChoiceButton] = []

@onready var _hint_label: Label = %HintLabel
@onready var _add_mode_button: Button = %AddModeButton
@onready var _enhance_mode_button: Button = %EnhanceModeButton
@onready var _add_panel: Control = %AddPanel
@onready var _enhance_panel: Control = %EnhancePanel
@onready var _color_buttons: Dictionary = {
	ManaColor.RED: %RedButton, ManaColor.BLUE: %BlueButton, ManaColor.YELLOW: %YellowButton}
@onready var _attack_button: Button = %AttackButton
@onready var _defense_button: Button = %DefenseButton
@onready var _bag_flow: Control = %BagFlow
@onready var _notice_label: Label = %NoticeLabel
@onready var _confirm_button: Button = %ConfirmButton
@onready var _menu_button: Button = %MenuButton


## run はマナ工房中のラン。on_add は追加が確定したときに色（ManaColor）で、on_enhance は強化が確定したときに（マナの個体ID, 強化の種類）で、
## 完了表示の後に1回だけ呼ぶ。suspend・retire はラン中メニューの中断・リタイア。done_seconds は完了表示の秒数（0以下なら待たずに通知する）。
## マナ工房でなければ push_error して null。
static func create(run: RunState, on_add: Callable, on_enhance: Callable, suspend: Callable, retire: Callable, done_seconds: float = DEFAULT_DONE_SECONDS) -> ManaWorkshopScreen:
	if run == null or not run.is_mana_workshop():
		push_error("マナ工房中のランが指定されていません。")
		return null
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as ManaWorkshopScreen
	screen._run = run
	screen._on_add = on_add
	screen._on_enhance = on_enhance
	screen._suspend = suspend
	screen._retire = retire
	screen._done_seconds = done_seconds
	return screen


func _ready() -> void:
	_hint_label.text = _HINT
	_add_mode_button.pressed.connect(_set_mode.bind(Mode.ADD))
	_enhance_mode_button.pressed.connect(_set_mode.bind(Mode.ENHANCE))
	for color in _color_buttons:
		(_color_buttons[color] as Button).pressed.connect(_toggle_color.bind(color))
	_attack_button.pressed.connect(_toggle_enhancement.bind(ManaEnhancement.ATTACK))
	_defense_button.pressed.connect(_toggle_enhancement.bind(ManaEnhancement.DEFENSE))
	for mana in _run.bag:
		var button := ManaChoiceButton.create()
		button.pressed.connect(_toggle_target.bind(mana.id))
		_bag_buttons.append(button)
		_bag_flow.add_child(button)
	var can_enhance: bool = _run.can_enhance_mana()
	_enhance_mode_button.disabled = not can_enhance
	_notice_label.visible = not can_enhance
	_notice_label.text = _NO_TARGET
	_confirm_button.pressed.connect(_confirm)
	_menu_button.pressed.connect(_open_menu)
	_refresh()


func _set_mode(mode: int) -> void:
	if _acted:
		return
	if mode == Mode.ENHANCE and not _run.can_enhance_mana():
		return
	_mode = mode
	_add_color = -1
	_target_id = 0
	_enhancement = ManaEnhancement.NONE
	_refresh()


func _toggle_color(color: int) -> void:
	if _acted or _mode != Mode.ADD:
		return
	_add_color = -1 if _add_color == color else color
	_refresh()


func _toggle_target(mana_id: int) -> void:
	if _acted or _mode != Mode.ENHANCE:
		return
	_target_id = 0 if _target_id == mana_id else mana_id
	_refresh()


func _toggle_enhancement(enhancement: int) -> void:
	if _acted or _mode != Mode.ENHANCE:
		return
	_enhancement = ManaEnhancement.NONE if _enhancement == enhancement else enhancement
	_refresh()


## 合法な選択が揃っているか（追加は色、強化は対象と種類）。
func is_ready_to_confirm() -> bool:
	if _mode == Mode.ADD:
		return _add_color >= 0
	return _mode == Mode.ENHANCE and _target_id != 0 and _enhancement != ManaEnhancement.NONE


## 選択の見た目を状態に合わせる（部品は作り直さず、選択・押せるかだけを更新する）。
func _refresh() -> void:
	_add_mode_button.theme_type_variation = &"SelectedCandidateCard" if _mode == Mode.ADD else &"CandidateCard"
	_enhance_mode_button.theme_type_variation = &"SelectedCandidateCard" if _mode == Mode.ENHANCE else &"CandidateCard"
	_add_panel.visible = _mode == Mode.ADD
	_enhance_panel.visible = _mode == Mode.ENHANCE
	for color in _color_buttons:
		(_color_buttons[color] as Button).theme_type_variation = &"SelectedCandidateCard" if color == _add_color else &"CandidateCard"
	_attack_button.theme_type_variation = &"SelectedCandidateCard" if _enhancement == ManaEnhancement.ATTACK else &"CandidateCard"
	_defense_button.theme_type_variation = &"SelectedCandidateCard" if _enhancement == ManaEnhancement.DEFENSE else &"CandidateCard"
	var bag := _run.bag
	for i in bag.size():
		_bag_buttons[i].show_permanent(bag[i], bag[i].id == _target_id, bag[i].enhancement == ManaEnhancement.NONE)
	_confirm_button.disabled = _acted or not is_ready_to_confirm()


func _confirm() -> void:
	if _acted or not is_ready_to_confirm():
		return
	_acted = true
	_confirm_button.disabled = true
	_add_mode_button.disabled = true
	_enhance_mode_button.disabled = true
	_hint_label.text = _DONE
	if _done_seconds <= 0.0:
		_notify()
		return
	await get_tree().create_timer(_done_seconds).timeout
	_notify()


func _notify() -> void:
	if _mode == Mode.ADD:
		_on_add.call(_add_color)
	else:
		_on_enhance.call(_target_id, _enhancement)


func _open_menu() -> void:
	if _acted or _menu != null:
		return
	_menu = RunMenu.create(_close_menu, func() -> void: _leave(_suspend), func() -> void: _leave(_retire))
	add_child(_menu)


func _leave(action: Callable) -> void:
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
