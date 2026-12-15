class_name ManaChoiceSection
extends VBoxContainer
## 見出しと、選択肢の実マナのボタンの並び。選んだ・選び直したマナのIDを通知するだけで、選択の中身（単一か複数か）は持ち主が決める。
## 見た目は ManaChoiceSection.tscn と Theme、ここは見出し・ボタンの数と選択状態の反映だけ。ボタンはIDで使い回す。

## 選択肢のマナが押された（IDを通知する）。
signal option_pressed(mana_id: int)

## 「ID → ボタン」の対応。
var _buttons: Dictionary = {}

@onready var _title_label: Label = %TitleLabel
@onready var _options: Control = %Options
@onready var _empty_label: Label = %EmptyLabel


## 見出しと選択肢を反映する。selected_ids に含まれるマナは選んでいる表示にする。
func show_options(title: String, options: Array[Mana], selected_ids: Array[int]) -> void:
	_title_label.text = title
	var ids: Array[String] = []
	for mana in options:
		ids.append(str(mana.id))
	PartSync.sync(_options, _buttons, ids, _create_button)
	for mana in options:
		(_buttons[str(mana.id)] as ManaChoiceButton).show_mana(mana, selected_ids.has(mana.id))
	_empty_label.visible = options.is_empty()


func _create_button(id: String) -> Node:
	var button := ManaChoiceButton.create()
	button.pressed.connect(func() -> void: option_pressed.emit(int(id)))
	return button
