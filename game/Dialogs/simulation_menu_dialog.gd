class_name SimulationMenuDialog
extends Control
## 戦闘シミュレーション中のメニュー（M4-SIM-001）。「戦闘に戻る」「メニューへ戻る」だけを置き、ランの中断・リタイアなど本編前提の項目は出さない。
## 暗幕が背景の操作を受け止める。閉じるのは呼び出し側。

const SCENE_PATH: String = "res://Dialogs/SimulationMenuDialog.tscn"

var _on_resume: Callable = Callable()
var _on_exit: Callable = Callable()
var _resolved: bool = false

@onready var _resume_button: Button = %ResumeButton
@onready var _exit_button: Button = %ExitButton


## on_resume は「戦闘に戻る」で、on_exit は「メニューへ戻る」で、それぞれ1回だけ呼ぶ。
static func create(on_resume: Callable, on_exit: Callable) -> SimulationMenuDialog:
	var dialog := (load(SCENE_PATH) as PackedScene).instantiate() as SimulationMenuDialog
	dialog._on_resume = on_resume
	dialog._on_exit = on_exit
	return dialog


func _ready() -> void:
	_resume_button.pressed.connect(_resolve.bind(_on_resume))
	_exit_button.pressed.connect(_resolve.bind(_on_exit))


func _resolve(action: Callable) -> void:
	if _resolved:
		return

	_resolved = true
	_resume_button.disabled = true
	_exit_button.disabled = true
	action.call()
