class_name PaymentSlotSection
extends VBoxContainer
## 支払いの枠1つ：見出し（「1枠目（赤）」）と、その枠に払える実マナの種類のボタンの並び（M4-UI-001「合法な実マナのみ候補」）。
## 押された種類の番号を通知するだけで、選択の整合は持ち主（PaymentSelection）が決める。
## 見た目は PaymentSlotSection.tscn と Theme、ここは見出し・ボタンの数と選択状態の反映だけ。ボタンは番号で使い回す。

## 選択肢の種類が押された（choices の中の番号を通知する）。
signal kind_pressed(index: int)

## 「番号 → ボタン」の対応。
var _buttons: Dictionary = {}

@onready var _title_label: Label = %TitleLabel
@onready var _options: Control = %Options


## 見出しと選択肢を反映する。selected は選んでいる種類（未選択なら null）。
func show_choices(title: String, choices: Array[ManaKind], selected: ManaKind) -> void:
	_title_label.text = title
	var ids: Array[String] = []
	for i in choices.size():
		ids.append(str(i))
	PartSync.sync(_options, _buttons, ids, _create_button)
	for i in choices.size():
		(_buttons[str(i)] as ManaChoiceButton).show_kind(choices[i], selected != null and choices[i].equals(selected))


func _create_button(id: String) -> Node:
	var button := ManaChoiceButton.create()
	button.pressed.connect(func() -> void: kind_pressed.emit(int(id)))
	return button
