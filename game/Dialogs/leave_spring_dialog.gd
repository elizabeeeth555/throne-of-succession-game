class_name LeaveSpringDialog
extends Control
## 治癒の泉から通常退場するときの確認（M4-SHOP-002）：「治癒の泉から離れますか？」「退場すると、この泉には戻れません。」、キャンセル／マップへ戻る。
## 暗幕が背景の操作を受け止める。「キャンセル」は自分で閉じ、「マップへ戻る」は confirmed を通知する（閉じるのは呼び出し側）。
## 見た目と文言は LeaveSpringDialog.tscn、ここは入力だけ。

## 「マップへ戻る」が押された。二重に押されないよう、通知の前にボタンは押せなくしてある。
signal confirmed

const SCENE_PATH: String = "res://Dialogs/LeaveSpringDialog.tscn"

@onready var _cancel_button: Button = %CancelButton
@onready var _confirm_button: Button = %ConfirmButton


static func create() -> LeaveSpringDialog:
	return (load(SCENE_PATH) as PackedScene).instantiate() as LeaveSpringDialog


func _ready() -> void:
	# queue_free は押されたボタンの処理が終わってから確認ごと解放する。
	_cancel_button.pressed.connect(queue_free)
	_confirm_button.pressed.connect(_on_confirm_pressed)


func _on_confirm_pressed() -> void:
	_cancel_button.disabled = true
	_confirm_button.disabled = true
	confirmed.emit()
