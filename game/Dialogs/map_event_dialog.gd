class_name MapEventDialog
extends Control
## 戦闘以外のマス（王門の支度場を含む）に入った後に、マップの上へ重ねるイベント画面（見出しと「通過する」）。暗幕が背景の操作を受け止める。
## 「通過する」は passed を通知する（閉じるのは呼び出し側。通過するとマップ画面ごと入れ替わる）。

## 「通過する」が押された。二重に押されないよう、通知の前にボタンは押せなくしてある。
signal passed

const SCENE_PATH: String = "res://Dialogs/MapEventDialog.tscn"

var _title: String = ""

@onready var _title_label: Label = %TitleLabel
@onready var _pass_button: Button = %PassButton


static func create(title: String) -> MapEventDialog:
	var dialog := (load(SCENE_PATH) as PackedScene).instantiate() as MapEventDialog
	dialog._title = title
	return dialog


func _ready() -> void:
	_title_label.text = _title
	_pass_button.pressed.connect(_on_pass_pressed)


func _on_pass_pressed() -> void:
	_pass_button.disabled = true
	passed.emit()
