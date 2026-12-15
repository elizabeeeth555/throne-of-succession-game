class_name AdvanceThroneDialog
extends Control
## 王門の支度場から王座の間へ進むときの確認（M4-SHOP-003）：「王座の間へ進みますか？」「支度場には戻れません。」、キャンセル／進む。
## 暗幕が背景の操作を受け止める。「キャンセル」は自分で閉じ、「進む」は confirmed を通知する（閉じるのは呼び出し側）。
## 見た目と文言は AdvanceThroneDialog.tscn、ここは入力だけ。

## 「進む」が押された。二重に押されないよう、通知の前にボタンは押せなくしてある。
signal confirmed

const SCENE_PATH: String = "res://Dialogs/AdvanceThroneDialog.tscn"

@onready var _cancel_button: Button = %CancelButton
@onready var _confirm_button: Button = %ConfirmButton


static func create() -> AdvanceThroneDialog:
	return (load(SCENE_PATH) as PackedScene).instantiate() as AdvanceThroneDialog


func _ready() -> void:
	# queue_free は押されたボタンの処理が終わってから確認ごと解放する。
	_cancel_button.pressed.connect(queue_free)
	_confirm_button.pressed.connect(_on_confirm_pressed)


func _on_confirm_pressed() -> void:
	_cancel_button.disabled = true
	_confirm_button.disabled = true
	confirmed.emit()
