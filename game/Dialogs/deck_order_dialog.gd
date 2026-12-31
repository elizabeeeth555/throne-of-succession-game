class_name DeckOrderDialog
extends Control
## デッキ全カードの順番と使用済みを確認する閲覧用の画面（M4-SIM-002）。手札・デッキ（上から下）・使用済み（使用順）・使い切りを並べる。
## 使用済みのカードのコストは、印字ではなく支払い結果（数える色。コスト0で使ったカードは「コスト0」）で表す。見た目と配置は DeckOrderDialog.tscn、ここは文字の反映だけ。閉じるのは呼び出し側。
## 暗幕が背景の操作を受け止める。

const SCENE_PATH: String = "res://Dialogs/DeckOrderDialog.tscn"
const _NONE_TEXT: String = "なし"

var _hand: Array[Playable] = []
var _rule: WaitingQueueHandRule = null
var _on_close: Callable = Callable()
var _closed: bool = false

@onready var _deck_heading_label: Label = %DeckHeadingLabel
@onready var _deck_label: Label = %DeckLabel
@onready var _hand_label: Label = %HandLabel
@onready var _used_heading_label: Label = %UsedHeadingLabel
@onready var _used_label: Label = %UsedLabel
@onready var _exhausted_label: Label = %ExhaustedLabel
@onready var _close_button: Button = %CloseButton


## hand は今の手札（左→右）、rule はデッキ・使用済み・使い切りを持つ手札の規則。on_close は「閉じる」で1回だけ呼ぶ。
static func create(hand: Array[Playable], rule: WaitingQueueHandRule, on_close: Callable) -> DeckOrderDialog:
	var dialog := (load(SCENE_PATH) as PackedScene).instantiate() as DeckOrderDialog
	dialog._hand = hand
	dialog._rule = rule
	dialog._on_close = on_close
	return dialog


func _ready() -> void:
	_deck_heading_label.text = "デッキ（上→下）　%d枚" % _rule.deck_cards().size()
	_deck_label.text = lines_of(_rule.deck_cards(), true)
	_hand_label.text = lines_of(_hand, false)
	_used_heading_label.text = "使用済み（使用順）　%d枚" % _rule.used_cards().size()
	_used_label.text = lines_of(_rule.used_cards(), true, _rule.column())
	_exhausted_label.text = lines_of(_rule.exhausted_cards(), false)
	_close_button.pressed.connect(_close)


## カードの並びを1行ずつの文にする（「1. 強撃（赤＋任意）」）。numbered なら番号を付ける。空なら「なし」。
## paid_by を渡すと、各カードのコストを支払い結果で表す（使用済みの並びだけ）。
static func lines_of(cards: Array[Playable], numbered: bool, paid_by: CardColumn = null) -> String:
	if cards.is_empty():
		return _NONE_TEXT
	var lines := PackedStringArray()
	for i in cards.size():
		lines.append(line_of(cards[i], i + 1 if numbered else 0, paid_by))
	return "\n".join(lines)


## カード1枚の行。number が正なら先頭に番号を付ける。paid_by があれば、コストを支払い結果で表す。
static func line_of(card: Playable, number: int = 0, paid_by: CardColumn = null) -> String:
	var instance := card as CardInstance
	var cost_text: String = PlayableText.cost_text(instance.cost) if paid_by == null else paid_text(card, paid_by)
	var text: String = "%s（%s）" % [instance.name, cost_text]
	return "%d. %s" % [number, text] if number > 0 else text


## 使用済みカードの支払い結果の文。コスト0で使ったら「コスト0」、数える色があれば「赤・青」、なければ「色なし」。
## 支払い結果が残っていなければ（列の外で使った）印字コスト。
static func paid_text(card: Playable, column: CardColumn) -> String:
	if column.was_free(card.key):
		return "コスト0"
	var colors: Array[int] = column.counted_colors_of(card.key)
	if colors.is_empty():
		return "色なし" if not (card as CardInstance).cost.is_empty() else PlayableText.cost_text(card.cost)
	var names := PackedStringArray()
	for color in colors:
		names.append(GameText.color(color))
	return "・".join(names)


func _close() -> void:
	if _closed:
		return

	_closed = true
	_close_button.disabled = true
	_on_close.call()
