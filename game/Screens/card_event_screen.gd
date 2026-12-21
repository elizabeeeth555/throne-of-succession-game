class_name CardEventScreen
extends Control
## カード獲得イベント（M4-REWARD-001）：流派（力・護・技）を選ぶとその流派の候補が確定し（流派は変えられない）、候補から獲得するか、見送ってマップへ進む。
## 見た目と配置は CardEventScreen.tscn、ここは状態の反映と入力だけ。候補の提示・選択・交換の入力は部品 CardOfferPanel が扱う。
## 流派を選んだ後の候補は、ランの状態（RunState.reward_offer）から出し直した画面で表示する（流派のボタンは押せず、選んだ流派だけ金枠と✓、ほかは減光）。
## 流派はマナ色と混同しないよう、中立色の紋章（.tscn のボタンの icon）と名前で示す。
## 流派を選ぶ前でも見送れる。報酬選択中は保存しないので、中断するとこのマスに入る前から再開する。

const SCENE_PATH: String = "res://Screens/CardEventScreen.tscn"
const _CHOOSE_HINT: String = "流派を選ぶと、その流派のカード候補が決まります（あとから変えられません）"
const _CHOSEN_HINT: String = "候補は確定しました。カードを1枚選んで獲得するか、見送ります"

var _run: RunState = null
var _on_style: Callable = Callable()
var _on_claim: Callable = Callable()
var _on_skip: Callable = Callable()
var _suspend: Callable = Callable()
var _retire: Callable = Callable()
var _acted: bool = false
var _menu: RunMenu = null

@onready var _hint_label: Label = %HintLabel
@onready var _power_button: Button = %PowerStyleButton
@onready var _guard_button: Button = %GuardStyleButton
@onready var _technique_button: Button = %TechniqueStyleButton
@onready var _offer_panel: CardOfferPanel = %CardOfferPanel
@onready var _menu_button: Button = %MenuButton
@onready var _run_view_button: RunViewButton = %RunViewButton


## run はカード獲得イベント中のラン。on_style は流派を選んだときに流派（CardStyle）で1回だけ呼ぶ。
## on_claim・on_skip・suspend・retire の呼び方は RewardScreen と同じ。カード獲得イベントでなければ push_error して null。
static func create(run: RunState, on_style: Callable, on_claim: Callable, on_skip: Callable, suspend: Callable, retire: Callable) -> CardEventScreen:
	if run == null or not run.is_card_event():
		push_error("カード獲得イベント中のランが指定されていません。")
		return null
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as CardEventScreen
	screen._run = run
	screen._on_style = on_style
	screen._on_claim = on_claim
	screen._on_skip = on_skip
	screen._suspend = suspend
	screen._retire = retire
	return screen


func _ready() -> void:
	var offer := _run.reward_offer
	var buttons: Dictionary = {CardStyle.POWER: _power_button, CardStyle.GUARD: _guard_button, CardStyle.TECHNIQUE: _technique_button}
	for style in buttons:
		var button: Button = buttons[style]
		if offer == null:
			button.pressed.connect(_choose_style.bind(style))
		# 選んだ後は3つとも押せず、選んだ流派だけ金枠と✓、ほかは無効の減光（画面共通の ChoiceState）。
		ChoiceState.apply(button, offer != null and style == offer.style, offer == null)
	_hint_label.text = _CHOOSE_HINT if offer == null else _CHOSEN_HINT
	_offer_panel.setup(_run, offer, _claim, _skip)
	_menu_button.pressed.connect(_open_menu)
	_run_view_button.setup(_run, self)


func _choose_style(style: int) -> void:
	_act(_on_style.bind(style))


func _claim(index: int, replace_card_id: int) -> void:
	_act(_on_claim.bind(index, replace_card_id))


func _skip() -> void:
	_act(_on_skip)


## この画面から先へ進む通知を1回だけ行う（流派・獲得・見送りとメニューのどれから押されても）。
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
