class_name RewardCardButton
extends Button
## 報酬・カード獲得で見せるカード1枚（名前・コスト・種類・流派・絵・効果）。候補（RewardCardButton.tscn）と、交換で手放すカードの一覧（OwnedCardButton.tscn。同じ部品の小さい版）に使う。
## 見た目と配置は .tscn と Theme（型バリエーション CandidateCard・SelectedCandidateCard）、ここは表示内容の反映と選択状態だけ。
## 押された通知は Button の pressed をそのまま使う。選択中は金枠と✓（set_selected）。

const SCENE_PATH: String = "res://Parts/RewardCardButton.tscn"
const OWNED_SCENE_PATH: String = "res://Parts/OwnedCardButton.tscn"
## コスト枠の玉の直径（部品 ManaOrb への指定）。
const _COST_ORB_DIAMETER: float = 16.0

## 表示しているカードの種類ID。
var card_id: String = ""

@onready var _name_label: Label = %NameLabel
@onready var _cost_orbs: Control = %CostOrbs
@onready var _kind_label: Label = %KindLabel
@onready var _style_label: Label = %StyleLabel
@onready var _tick_badge: Control = %TickBadge
@onready var _art: ArtFrame = %ArtFrame
@onready var _effect_label: Label = %EffectLabel

var _pending: CardInstance = null


## 候補のカード（大きい版）。
static func create(card: CardInstance) -> RewardCardButton:
	return _create(SCENE_PATH, card)


## 所持カードの一覧に並べるカード（小さい版）。
static func create_owned(card: CardInstance) -> RewardCardButton:
	return _create(OWNED_SCENE_PATH, card)


static func _create(path: String, card: CardInstance) -> RewardCardButton:
	var button := (load(path) as PackedScene).instantiate() as RewardCardButton
	button._pending = card
	return button


func _ready() -> void:
	var card := _pending
	card_id = card.definition.id
	_name_label.text = card.name
	_kind_label.text = GameText.card_kind(card.kind)
	_style_label.text = GameText.style(card.definition.style)
	ManaOrb.sync(_cost_orbs, card.cost.size(), func(orb: ManaOrb, i: int) -> void: orb.show_slot(card.cost[i], _COST_ORB_DIAMETER))
	_art.show_art(AssetIds.card_art(card.definition.id), "カード絵")
	_effect_label.text = PlayableText.describe(card)
	set_selected(false)


## 選択中の見た目（金枠と✓）にするか。
func set_selected(selected: bool) -> void:
	theme_type_variation = &"SelectedCandidateCard" if selected else &"CandidateCard"
	_tick_badge.visible = selected
