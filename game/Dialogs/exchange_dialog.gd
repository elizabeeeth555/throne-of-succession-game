class_name ExchangeDialog
extends Control
## 所持カードが上限（9枚）のときの交換：獲得するカードと引き換えに手放す1枚を、デッキと控えの一覧から選ぶ（M4-REWARD-001）。
## 選択は金枠、同じカードの再クリックで解除、未選択では確定できない。キャンセルは何も変えずに閉じる（閉じるのは呼び出し側）。
## 見た目と配置は ExchangeDialog.tscn、ここは状態の反映と入力だけ。

## 手放すカードが確定した（個体ID）。二重に押されないよう、通知の前にボタンは押せなくしてある。
signal confirmed(card_id: int)
## キャンセルされた。
signal cancelled

const SCENE_PATH: String = "res://Dialogs/ExchangeDialog.tscn"

var _gain_name: String = ""
var _deck: Array[RunCard] = []
var _reserve: Array[RunCard] = []
## 選択中のカードの個体ID。未選択は 0。
var _selected_id: int = 0
## 個体ID → RewardCardButton
var _buttons: Dictionary = {}
var _acted: bool = false

@onready var _message_label: Label = %MessageLabel
@onready var _deck_row: HBoxContainer = %DeckRow
@onready var _reserve_row: HBoxContainer = %ReserveRow
@onready var _cancel_button: Button = %CancelButton
@onready var _confirm_button: Button = %ConfirmButton


## gain_name は獲得するカードの名前、deck・reserve は今の所持カード。
static func create(gain_name: String, deck: Array[RunCard], reserve: Array[RunCard]) -> ExchangeDialog:
	var dialog := (load(SCENE_PATH) as PackedScene).instantiate() as ExchangeDialog
	dialog._gain_name = gain_name
	dialog._deck = deck
	dialog._reserve = reserve
	return dialog


func _ready() -> void:
	_message_label.text = "「%s」を獲得するため、手放すカードを1枚選んでください。" % _gain_name
	_add_cards(_deck_row, _deck)
	_add_cards(_reserve_row, _reserve)
	_cancel_button.pressed.connect(_on_cancel_pressed)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_update_selection()


## 選択中のカードの個体ID。未選択は 0。
func selected_id() -> int:
	return _selected_id


func _add_cards(row: HBoxContainer, cards: Array[RunCard]) -> void:
	for card in cards:
		var button := RewardCardButton.create_owned(CardInstance.new(card.id, CardCatalog.get_definition(card.card), card.is_upgraded))
		button.pressed.connect(_toggle.bind(card.id))
		_buttons[card.id] = button
		row.add_child(button)


func _toggle(card_id: int) -> void:
	if _acted:
		return
	_selected_id = 0 if _selected_id == card_id else card_id
	_update_selection()


func _update_selection() -> void:
	for id in _buttons:
		(_buttons[id] as RewardCardButton).set_selected(id == _selected_id)
	_confirm_button.disabled = _selected_id == 0 or _acted


func _on_confirm_pressed() -> void:
	if _selected_id == 0 or _acted:
		return
	_acted = true
	_update_selection()
	confirmed.emit(_selected_id)


func _on_cancel_pressed() -> void:
	if _acted:
		return
	cancelled.emit()
