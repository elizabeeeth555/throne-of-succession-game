class_name Modal
extends Control
## 画面全体を覆う暗幕と、中央の縦型の枠。暗幕がクリックを受け止めるので、表示中は背景を操作できない（M4-UI-001「背景操作禁止」）。

## 中身を入れる縦の並び。
var content: VBoxContainer


## 暗幕と枠だけのモーダルを作る。
static func with_width(width: float) -> Modal:
	var modal := Modal.new()
	modal.build(width)
	return modal


## 暗幕と枠を組み立てる。派生した画面は、作った直後にこれを呼んでから中身を足す。
func build(width: float) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var scrim := ColorRect.new()
	scrim.color = Palette.SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scrim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	var frame := Widgets.panel(Widgets.box(Palette.DIALOG_BG, Palette.DIALOG_BORDER, 1, 10, 18))
	frame.custom_minimum_size = Vector2(width, 0)
	content = Widgets.column(10)
	frame.add_child(content)
	center.add_child(frame)
	add_child(center)


## 「キャンセル」と「確定」などの2つのボタンの行を足す。{"cancel": Button, "confirm": Button} を返す。
func add_actions(cancel_text: String, confirm_text: String) -> Dictionary:
	var action_row := Widgets.row(12)
	var cancel := Widgets.button(cancel_text)
	var confirm := Widgets.button(confirm_text, true)
	for button in [cancel, confirm]:
		button.custom_minimum_size = Vector2(0, 40)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_row.add_child(button)
	content.add_child(action_row)
	return {"cancel": cancel, "confirm": confirm}


## 中央寄せのラベルを足す。
func add_centered_label(text: String, font_size: int, color: Color) -> Label:
	var result := Widgets.wrapped_label(text, font_size, color)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(result)
	return result
