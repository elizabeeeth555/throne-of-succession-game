class_name SaveDialog
extends Modal
## 自ターンを終えるときに、マナプールへ保存するマナを選ぶ画面（M4-UI-001）。
## 候補・初期の選択・上限は保存候補の状態（PoolSaveSelection）の答えをそのまま出す（前ターンの持ち越し分は候補にない）。
## 個別に外して選び直せ、0〜上限個で確定する。キャンセルでは何も変えない。

var _selection: PoolSaveSelection = null
var _on_confirm: Callable = Callable()
var _on_cancel: Callable = Callable()
var _choices: HBoxContainer = null
var _count: Label = null
var _notice: Label = null
var _resolved: bool = false


## selection は保存候補（候補がある＝is_needed のときだけ開く）。
## on_confirm は確定を押したときに、選んだマナのID（Array[int]）で1回だけ呼ぶ。on_cancel はキャンセルを押したときに1回だけ呼ぶ。
static func create(selection: PoolSaveSelection, on_confirm: Callable, on_cancel: Callable) -> SaveDialog:
	var dialog := SaveDialog.new()
	dialog._selection = selection
	dialog._on_confirm = on_confirm
	dialog._on_cancel = on_cancel
	dialog.build(420)
	dialog.add_centered_label("ターン終了", 22, Color("#efe4cb"))
	dialog.add_centered_label("次の自ターンに持ち越すマナを選ぶ。選ばなかったマナは消える。", 12, Palette.MUTED)
	dialog._choices = Widgets.row(17)
	dialog._choices.alignment = BoxContainer.ALIGNMENT_CENTER
	dialog._choices.custom_minimum_size = Vector2(0, 56)
	dialog.content.add_child(dialog._choices)
	dialog._count = dialog.add_centered_label("", 13, Palette.TEXT)
	dialog._notice = dialog.add_centered_label("", 12, Palette.ERROR)
	var buttons := dialog.add_actions("キャンセル", "ターン終了")
	var cancel: Button = buttons["cancel"]
	var confirm: Button = buttons["confirm"]
	cancel.pressed.connect(dialog._cancel)
	confirm.pressed.connect(dialog._confirm.bind(confirm))
	dialog._render_choices()
	return dialog


func _render_choices() -> void:
	Widgets.clear_children(_choices)
	var selected := _selection.selected()
	for mana in _selection.candidates:
		_choices.add_child(_create_choice(mana, selected.has(mana.id)))

	_count.text = "保存 %d / %d" % [selected.size(), _selection.max_count]


func _create_choice(mana: Mana, selected: bool) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.flat = true
	button.tooltip_text = GameText.mana(mana)
	var orb := ManaOrb.for_mana(mana, 42, selected)
	button.custom_minimum_size = orb.custom_minimum_size + Vector2(8, 8)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.add_child(orb)
	button.add_child(center)
	button.pressed.connect(_on_choice_pressed.bind(mana.id))
	return button


func _on_choice_pressed(mana_id: int) -> void:
	if _resolved:
		return

	_notice.text = "" if _selection.toggle(mana_id) else "保存できるのは%d個までです。外してから選び直してください。" % _selection.max_count
	_render_choices.call_deferred()


func _confirm(confirm: Button) -> void:
	if _resolved:
		return

	_resolved = true
	confirm.disabled = true
	_on_confirm.call(_selection.selected())


func _cancel() -> void:
	if _resolved:
		return

	_resolved = true
	_on_cancel.call()
