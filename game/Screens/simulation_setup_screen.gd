class_name SimulationSetupScreen
extends Control
## 戦闘シミュレーションの開始時に、手札の方式（回数制／循環制の手札3枚・5枚）を選ぶ画面（M4-SIM-001）。
## 見た目と配置は SimulationSetupScreen.tscn、ここは入力だけ。ランも保存データも持たない。

const SCENE_PATH: String = "res://Screens/SimulationSetupScreen.tscn"

var _on_start: Callable = Callable()
var _on_back: Callable = Callable()
var _acted: bool = false

@onready var _count_button: Button = %CountButton
@onready var _circulation_3_button: Button = %Circulation3Button
@onready var _circulation_5_button: Button = %Circulation5Button
@onready var _back_button: Button = %BackButton


## on_start は選んだ方式で1回だけ呼ぶ（引数は循環制の手札の枚数。回数制は0）。on_back は「タイトルへ戻る」で1回だけ呼ぶ。
static func create(on_start: Callable, on_back: Callable) -> SimulationSetupScreen:
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as SimulationSetupScreen
	screen._on_start = on_start
	screen._on_back = on_back
	return screen


func _ready() -> void:
	_count_button.pressed.connect(_start.bind(0))
	_circulation_3_button.pressed.connect(_start.bind(3))
	_circulation_5_button.pressed.connect(_start.bind(5))
	_back_button.pressed.connect(_back)


func _start(hand_size: int) -> void:
	if _acted:
		return

	_acted = true
	_on_start.call(hand_size)


func _back() -> void:
	if _acted:
		return

	_acted = true
	_on_back.call()
