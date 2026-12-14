class_name DiscardConfirmDialog
extends Control
## 既存のランの保存データを破棄して新しいランを始めるかの確認（M4-RUN-001）。暗幕が背景の操作を受け止める。
## 「やめる」は自分で閉じ、「破棄して始める」は confirmed を通知する（閉じるのは呼び出し側）。

## 「破棄して始める」が押された。二重に押されないよう、通知の前にボタンは押せなくしてある。
signal confirmed

const SCENE_PATH: String = "res://Dialogs/DiscardConfirmDialog.tscn"

var _message: String = ""

@onready var _message_label: Label = %MessageLabel
@onready var _cancel_button: Button = %CancelButton
@onready var _confirm_button: Button = %ConfirmButton


## message は本文（保存データの状態に合わせた説明）。
static func create(message: String) -> DiscardConfirmDialog:
	var dialog := (load(SCENE_PATH) as PackedScene).instantiate() as DiscardConfirmDialog
	dialog._message = message
	return dialog


func _ready() -> void:
	_message_label.text = _message
	# queue_free は押されたボタンの処理が終わってから確認ごと解放する。
	_cancel_button.pressed.connect(queue_free)
	_confirm_button.pressed.connect(_on_confirm_pressed)


func _on_confirm_pressed() -> void:
	_cancel_button.disabled = true
	_confirm_button.disabled = true
	confirmed.emit()
