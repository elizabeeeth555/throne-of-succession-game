class_name ResultScreen
extends Control
## ランの結果画面（M4-RUN-003）：結果・終了地点・英雄（名前・立ち絵・流派・終了時HP）・最終到達マス・撃破数・プレイ時間・
## 最終デッキ・控え・恒久袋・刻印を文字の一覧で出す。値は終わったランの状態（RunState）から読むだけで、戦闘内の一時変化は含まない。
## 見た目と配置は ResultScreen.tscn、ここは状態の反映と入力だけ。
## 「タイトルへ戻る」「新しいランを始める」は追加確認なしで呼ぶ。中断・再開の操作は置かない。

const SCENE_PATH: String = "res://Screens/ResultScreen.tscn"

var _run: RunState = null
var _to_title: Callable = Callable()
var _new_run: Callable = Callable()
var _acted: bool = false

@onready var _outcome_label: Label = %OutcomeLabel
@onready var _portrait_placeholder: Control = %PortraitPlaceholder
@onready var _placeholder_label: Label = %PlaceholderLabel
@onready var _portrait_image: TextureRect = %PortraitImage
@onready var _outcome_value_label: Label = %OutcomeValueLabel
@onready var _end_point_value_label: Label = %EndPointValueLabel
@onready var _hero_value_label: Label = %HeroValueLabel
@onready var _hp_value_label: Label = %HpValueLabel
@onready var _reached_value_label: Label = %ReachedValueLabel
@onready var _defeated_value_label: Label = %DefeatedValueLabel
@onready var _play_time_value_label: Label = %PlayTimeValueLabel
@onready var _deck_value_label: Label = %DeckValueLabel
@onready var _reserve_value_label: Label = %ReserveValueLabel
@onready var _bag_value_label: Label = %BagValueLabel
@onready var _inscription_value_label: Label = %InscriptionValueLabel
@onready var _to_title_button: Button = %ToTitleButton
@onready var _new_run_button: Button = %NewRunButton


## run は終わったラン。to_title は「タイトルへ戻る」、new_run は「新しいランを始める」を押したときに呼ぶ。
## ランが終わっていない場合は、エラーにして null を返す。
static func create(run: RunState, to_title: Callable, new_run: Callable) -> ResultScreen:
	if run == null or run.outcome == null:
		push_error("ランが終わっていません。")
		return null

	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as ResultScreen
	screen._run = run
	screen._to_title = to_title
	screen._new_run = new_run
	return screen


func _ready() -> void:
	var outcome: int = _run.outcome
	# 結果の見出しの色は結果ごと（見た目はTheme側の型バリエーション）。
	match outcome:
		RunOutcome.VICTORY:
			_outcome_label.theme_type_variation = &"ResultOutcomeVictoryLabel"
		RunOutcome.RETIRED:
			_outcome_label.theme_type_variation = &"ResultOutcomeRetiredLabel"
		_:
			_outcome_label.theme_type_variation = &"ResultOutcomeDefeatLabel"
	_outcome_label.text = GameText.outcome(outcome)

	var hero := _run.hero
	var texture := AssetLibrary.texture(AssetIds.hero_portrait(hero.appearance))
	_portrait_image.texture = texture
	_portrait_image.visible = texture != null
	_portrait_placeholder.visible = texture == null
	_placeholder_label.text = "%s\n（立ち絵）" % hero.name

	_outcome_value_label.text = GameText.outcome(outcome)
	_end_point_value_label.text = _end_point()
	_hero_value_label.text = "%s（%s）" % [hero.name, GameText.style(hero.style)]
	_hp_value_label.text = "%d / %d" % [_run.hp, RunState.MAX_HP]
	_reached_value_label.text = _reached_row()
	_defeated_value_label.text = "%d" % _run.defeated
	_play_time_value_label.text = GameText.play_time(_run.play_time_ticks)
	_deck_value_label.text = _cards(_run.deck)
	_reserve_value_label.text = _cards(_run.reserve)
	_bag_value_label.text = _bag()
	_inscription_value_label.text = InscriptionText.describe(_run.inscription)

	_to_title_button.pressed.connect(_act.bind(_to_title))
	_new_run_button.pressed.connect(_act.bind(_new_run))


## 終了地点：マスの番号と種類（戦闘のマスなら敵の名前も）。どのマスにも入っていなければ出発前。
func _end_point() -> String:
	var current := _run.current
	if current == null:
		return "出発前"

	var node := _run.map.node_at(current)
	var place: String = GameText.node_kind(node.kind) if current.row > RunMap.LAST_ROW \
		else "%s %s" % [GameText.row(current.row), GameText.node_kind(node.kind)]
	var encounter := _run.current_encounter
	if encounter != null and not encounter.enemy.is_empty():
		return "%s（%s）" % [place, EnemyRoster.name_of(encounter.enemy)]
	return place


## 最終到達マス：マップ画面の進行と同じ「08 / 13」の形（王戦のマスは「王戦」）。
func _reached_row() -> String:
	var current := _run.current
	if current == null:
		return "出発前"
	if current.row > RunMap.LAST_ROW:
		return GameText.row(current.row)
	return "%s / %d" % [GameText.row(current.row), RunMap.LAST_ROW]


static func _cards(cards: Array[RunCard]) -> String:
	var names := PackedStringArray()
	for card in cards:
		names.append(CardCatalog.get_definition(card.card).name + ("＋" if card.is_upgraded else ""))
	return "・".join(names) if not names.is_empty() else "なし"


func _bag() -> String:
	var parts := PackedStringArray()
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		var count: int = _run.bag.filter(func(m: PermanentMana) -> bool: return m.color == color).size()
		if count > 0:
			parts.append("%s%d" % [GameText.color(color), count])
	return "・".join(parts) if not parts.is_empty() else "なし"


## 遷移の通知。二重に押されても、もう一方のボタンと合わせて1回だけ呼ぶ。
func _act(action: Callable) -> void:
	if _acted:
		return

	_acted = true
	_to_title_button.disabled = true
	_new_run_button.disabled = true
	action.call()
