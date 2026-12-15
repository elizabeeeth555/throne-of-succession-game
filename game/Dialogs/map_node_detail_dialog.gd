class_name MapNodeDetailDialog
extends Control
## マップで選べるマスの詳細（移動確認）：番号と種類、入る前から敵が決まっているマス（エリート戦・王戦）は敵名、
## その敵の行動が準備中で代わりの敵の行動で戦う場合はその注意書き。暗幕が背景の操作を受け止める。
## 「やめる」は自分で閉じ、「このマスへ進む」は confirmed を通知する（閉じるのは呼び出し側）。

## 「このマスへ進む」が押された。二重に押されないよう、通知の前にボタンは押せなくしてある。
signal confirmed

const SCENE_PATH: String = "res://Dialogs/MapNodeDetailDialog.tscn"

var _title: String = ""
var _enemy_name: String = ""
var _substitute_note: String = ""

@onready var _title_label: Label = %TitleLabel
@onready var _enemy_label: Label = %EnemyLabel
@onready var _substitute_note_label: Label = %SubstituteNoteLabel
@onready var _cancel_button: Button = %CancelButton
@onready var _confirm_button: Button = %ConfirmButton


## enemy_name・substitute_note は、敵が決まっていない（または代わりの敵でない）ときは空文字。
static func create(title: String, enemy_name: String, substitute_note: String) -> MapNodeDetailDialog:
	var dialog := (load(SCENE_PATH) as PackedScene).instantiate() as MapNodeDetailDialog
	dialog._title = title
	dialog._enemy_name = enemy_name
	dialog._substitute_note = substitute_note
	return dialog


func _ready() -> void:
	_title_label.text = _title
	_enemy_label.text = "敵：%s" % _enemy_name
	_enemy_label.visible = not _enemy_name.is_empty()
	_substitute_note_label.text = _substitute_note
	_substitute_note_label.visible = not _substitute_note.is_empty()
	# queue_free は押されたボタンの処理が終わってから確認ごと解放する。
	_cancel_button.pressed.connect(queue_free)
	_confirm_button.pressed.connect(_on_confirm_pressed)


func _on_confirm_pressed() -> void:
	_cancel_button.disabled = true
	_confirm_button.disabled = true
	confirmed.emit()
