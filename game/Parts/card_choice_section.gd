class_name CardChoiceSection
extends VBoxContainer
## 見出しと、選択肢のカードのボタンの並び（整列・底送り・サーチ。M4-SIM-002）。押されたカードの個体IDを通知するだけで、選び方の規則は持ち主が決める。
## 見た目は CardChoiceSection.tscn と Theme、ここは見出し・ボタンの数と選択状態の反映だけ。ボタンは個体IDで使い回す。

## 選択肢のカードが押された（個体IDを通知する）。
signal card_pressed(key: int)

## 「個体ID → ボタン」の対応。
var _buttons: Dictionary = {}

@onready var _title_label: Label = %TitleLabel
@onready var _options: Control = %Options


## 見出しと選択肢を反映する。picked は選んだカードの個体ID（選んだ順）。numbered なら選んだ順の番号を付ける。
func show_cards(title: String, cards: Array[Playable], picked: Array, numbered: bool) -> void:
	_title_label.text = title
	var ids: Array[String] = []
	for card in cards:
		ids.append(str(card.key))
	PartSync.sync(_options, _buttons, ids, _create_button)
	for card in cards:
		(_buttons[str(card.key)] as CardChoiceButton).show_card(card, picked.find(card.key) + 1, numbered)


func _create_button(id: String) -> Node:
	var button := CardChoiceButton.create()
	button.pressed.connect(func() -> void: card_pressed.emit(int(id)))
	return button
