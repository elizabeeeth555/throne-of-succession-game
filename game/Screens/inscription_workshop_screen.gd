class_name InscriptionWorkshopScreen
extends Control
## 刻印工房（M4-INS-002）：条件を確定してから効果を1つへ交換し、刻印を作り替える。
## 見た目と配置は InscriptionWorkshopScreen.tscn、ここは状態の反映と入力だけ。
## 条件の段階：低・中・高から各1個の候補と現条件の維持の4択（再クリックで解除）。同調を新しく選ぶときは確定前に色を指定する。
## 現条件が同調のまま維持するときだけ「色を調整する」が出て、確定で色を反映し、調整をやめれば色を維持する。確定した条件へは戻れない。
## 効果の段階：効果候補2個から必ず1つへ交換する。確定後は新しい刻印だけを短く表示し、呼び出し側へ通知する。
## 条件の確定後の画面は、ランの状態（RunState.inscription_offer）から出し直した画面で表示する。途中は保存しない（中断するとこのマスに入る前から再開する）。

const SCENE_PATH: String = "res://Screens/InscriptionWorkshopScreen.tscn"
## 完了表示を出してから通知するまでの秒数（既定）。
const DEFAULT_DONE_SECONDS: float = 0.8

const _CONDITION_HINT: String = "条件を選んでください（確定すると戻れません）。現条件の維持も選べます"
const _EFFECT_HINT: String = "効果を1つ選んで交換してください（必ず交換します）"
const _DONE: String = "刻印が完成しました。次の戦闘から反映されます"

var _run: RunState = null
var _on_condition: Callable = Callable()
var _on_effect: Callable = Callable()
var _suspend: Callable = Callable()
var _retire: Callable = Callable()
var _done_seconds: float = DEFAULT_DONE_SECONDS
var _selected: String = ""
var _color: int = -1
var _adjusting: bool = false
var _acted: bool = false
var _menu: RunMenu = null

@onready var _hint_label: Label = %HintLabel
@onready var _current_label: Label = %CurrentLabel
@onready var _condition_panel: Control = %ConditionPanel
@onready var _condition_buttons: Array[Button] = [%ConditionButton0, %ConditionButton1, %ConditionButton2]
@onready var _keep_button: Button = %KeepButton
@onready var _color_row: Control = %ColorRow
@onready var _color_buttons: Dictionary = {ManaColor.RED: %RedButton, ManaColor.BLUE: %BlueButton, ManaColor.YELLOW: %YellowButton}
@onready var _adjust_button: Button = %AdjustButton
@onready var _effect_panel: Control = %EffectPanel
@onready var _effect_buttons: Array[Button] = [%EffectButton0, %EffectButton1]
@onready var _confirm_button: Button = %ConfirmButton
@onready var _menu_button: Button = %MenuButton
@onready var _run_view_button: RunViewButton = %RunViewButton


## run は刻印工房中で、候補が確定している（begin_inscription_workshop 済み）ラン。
## on_condition は条件を確定したときに（条件ID, 色（ManaColor。色を指定しないなら null））で、on_effect は効果を確定したときに効果IDで、
## 完了表示の後に1回だけ呼ぶ（on_condition は表示なしですぐ）。suspend・retire はラン中メニューの中断・リタイア。done_seconds は完了表示の秒数（0以下なら待たずに通知する）。
## 刻印工房でない、または候補がなければ push_error して null。
static func create(run: RunState, on_condition: Callable, on_effect: Callable, suspend: Callable, retire: Callable, done_seconds: float = DEFAULT_DONE_SECONDS) -> InscriptionWorkshopScreen:
	if run == null or not run.is_inscription_workshop() or run.inscription_offer == null:
		push_error("刻印工房中のランが指定されていません。")
		return null
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as InscriptionWorkshopScreen
	screen._run = run
	screen._on_condition = on_condition
	screen._on_effect = on_effect
	screen._suspend = suspend
	screen._retire = retire
	screen._done_seconds = done_seconds
	return screen


func _ready() -> void:
	var offer := _run.inscription_offer
	var in_condition_stage: bool = offer.stage == InscriptionOffer.Stage.CONDITION
	_condition_panel.visible = in_condition_stage
	_effect_panel.visible = not in_condition_stage
	if in_condition_stage:
		_hint_label.text = _CONDITION_HINT
		_current_label.text = "現在の刻印　%s" % InscriptionText.describe(_run.inscription)
		_confirm_button.text = "この条件で確定"
		for i in _condition_buttons.size():
			var condition: String = offer.conditions[i]
			_condition_buttons[i].text = _condition_text(condition)
			_condition_buttons[i].pressed.connect(_select.bind(condition))
		_keep_button.text = "現条件を維持\n" + _condition_text(_run.inscription.condition)
		_keep_button.pressed.connect(_select.bind(_run.inscription.condition))
		for color in _color_buttons:
			(_color_buttons[color] as Button).pressed.connect(_toggle_color.bind(color))
		_adjust_button.pressed.connect(_toggle_adjust)
	else:
		_hint_label.text = _EFFECT_HINT
		_current_label.text = "条件：%s　現在の効果：%s（交換します）" % [_condition_label(offer.condition, offer.condition_color), InscriptionText.effect_text(_run.inscription.effect)]
		_confirm_button.text = "この効果へ交換"
		for i in _effect_buttons.size():
			_effect_buttons[i].text = InscriptionText.effect_text(offer.effects[i])
			_effect_buttons[i].pressed.connect(_select.bind(offer.effects[i]))
	_confirm_button.pressed.connect(_confirm)
	_menu_button.pressed.connect(_open_menu)
	_run_view_button.setup(_run, self)
	_refresh()


func _condition_text(condition: String) -> String:
	return "%s\n%s" % [InscriptionText.condition_name(condition), InscriptionText.condition_rule(condition)]


func _condition_label(condition: String, color: Variant) -> String:
	return InscriptionText.condition_name(condition) + ("" if color == null else "（%s）" % InscriptionText.color_name(color))


## 条件・効果の選択（再クリックで解除）。選び直すと色の指定・調整は解除する。
func _select(id: String) -> void:
	if _acted:
		return
	_selected = "" if _selected == id else id
	_color = -1
	_adjusting = false
	_refresh()


func _toggle_color(color: int) -> void:
	if _acted or not _needs_color_input():
		return
	_color = -1 if _color == color else color
	_refresh()


## 現条件が同調のまま維持するときの色の調整。始めると今の色を選んだ状態になり、やめると色は維持される。
func _toggle_adjust() -> void:
	if _acted or not _is_keeping_color_condition():
		return
	_adjusting = not _adjusting
	_color = _run.inscription.condition_color if _adjusting else -1
	_refresh()


func _is_condition_stage() -> bool:
	return _run.inscription_offer.stage == InscriptionOffer.Stage.CONDITION


func _is_keeping_color_condition() -> bool:
	return _is_condition_stage() and _selected != "" and _selected == _run.inscription.condition and InscriptionCatalog.workshop_pool().needs_color(_selected)


## 色の指定が要る（同調を新しく選んだ）、または色を調整している。
func _needs_color_input() -> bool:
	if not _is_condition_stage() or _selected == "" or not InscriptionCatalog.workshop_pool().needs_color(_selected):
		return false
	return _adjusting if _selected == _run.inscription.condition else true


## 確定できるか（条件は色が要るなら色が揃っていること、効果は選んでいること）。
func is_ready_to_confirm() -> bool:
	if _selected == "":
		return false
	return _color >= 0 or not _needs_color_input()


func _refresh() -> void:
	if _is_condition_stage():
		for i in _condition_buttons.size():
			_mark(_condition_buttons[i], _selected == _run.inscription_offer.conditions[i])
		_mark(_keep_button, _selected == _run.inscription.condition)
		_color_row.visible = _needs_color_input()
		_adjust_button.visible = _is_keeping_color_condition()
		_adjust_button.text = "色の調整をやめる（今の色を維持）" if _adjusting else "色を調整する"
		for color in _color_buttons:
			_mark(_color_buttons[color], color == _color)
	else:
		for i in _effect_buttons.size():
			_mark(_effect_buttons[i], _selected == _run.inscription_offer.effects[i])
	_confirm_button.disabled = _acted or not is_ready_to_confirm()


## 選択強調・無効の見た目は画面共通の ChoiceState（確定後は選んだもの以外を減光する）。
func _mark(button: Button, selected: bool) -> void:
	ChoiceState.apply(button, selected, not _acted)


func _confirm() -> void:
	if _acted or not is_ready_to_confirm():
		return
	_acted = true
	_refresh()
	if _is_condition_stage():
		var color: Variant = null
		if InscriptionCatalog.workshop_pool().needs_color(_selected) and _color >= 0:
			color = _color
		_on_condition.call(_selected, color)
		return
	var offer := _run.inscription_offer
	_condition_panel.visible = false
	_effect_panel.visible = false
	_hint_label.text = _DONE
	_current_label.text = InscriptionText.describe(Inscription.new(offer.condition, offer.condition_color, _selected))
	if _done_seconds > 0.0:
		await get_tree().create_timer(_done_seconds).timeout
	_on_effect.call(_selected)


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
