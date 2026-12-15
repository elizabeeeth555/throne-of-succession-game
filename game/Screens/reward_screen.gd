class_name RewardScreen
extends Control
## 戦闘の勝利報酬（M4-REWARD-001）：受け取った通貨と、カード3候補（無料で0〜1枚獲得）。見た目と配置は RewardScreen.tscn、ここは状態の反映と入力だけ。
## 候補の提示・選択・交換の入力は部品 CardOfferPanel が扱う。獲得・見送りが決まったら通知し、マップへ戻るのは呼び出し側（ランの状態から画面を出し直す）。
## ラン中メニュー（RunMenu）は、マップ・戦闘と同じく開ける。報酬選択中は保存しないので、中断すると戦闘の開始前から再開する。

const SCENE_PATH: String = "res://Screens/RewardScreen.tscn"

var _run: RunState = null
var _on_claim: Callable = Callable()
var _on_skip: Callable = Callable()
var _suspend: Callable = Callable()
var _retire: Callable = Callable()
var _acted: bool = false
var _menu: RunMenu = null

@onready var _gain_label: Label = %GainLabel
@onready var _status_label: Label = %StatusLabel
@onready var _offer_panel: CardOfferPanel = %CardOfferPanel
@onready var _menu_button: Button = %MenuButton


## run は報酬の段階（RunPhase.REWARD）のラン。on_claim は獲得が確定したときに（候補の番号, 交換で手放すカードの個体ID）で、on_skip は見送りが確定したときに、1回だけ呼ぶ。
## suspend・retire はラン中メニューで中断・リタイアを確定したときに呼ぶ。報酬の段階でなければ push_error して null。
static func create(run: RunState, on_claim: Callable, on_skip: Callable, suspend: Callable, retire: Callable) -> RewardScreen:
	if run == null or run.phase != RunPhase.REWARD or run.reward_offer == null:
		push_error("報酬の段階のランが指定されていません。")
		return null
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as RewardScreen
	screen._run = run
	screen._on_claim = on_claim
	screen._on_skip = on_skip
	screen._suspend = suspend
	screen._retire = retire
	return screen


func _ready() -> void:
	_gain_label.text = "通貨 +%d" % _run.reward_offer.gold
	_status_label.text = "所持金 %d　　HP %d / %d" % [_run.gold, _run.hp, RunState.MAX_HP]
	_offer_panel.setup(_run, _run.reward_offer, _claim, _skip)
	_menu_button.pressed.connect(_open_menu)


func _claim(index: int, replace_card_id: int) -> void:
	_act(_on_claim.bind(index, replace_card_id))


func _skip() -> void:
	_act(_on_skip)


## この画面から先へ進む通知を1回だけ行う（獲得・見送りとメニューのどれから押されても）。
func _act(action: Callable) -> void:
	if _acted:
		return
	_acted = true
	action.call()


func _open_menu() -> void:
	if _acted or _menu != null:
		return
	_menu = RunMenu.create(_close_menu, func() -> void: _act(_suspend), func() -> void: _act(_retire))
	add_child(_menu)


func _close_menu() -> void:
	if _menu == null:
		return
	remove_child(_menu)
	_menu.queue_free()
	_menu = null
