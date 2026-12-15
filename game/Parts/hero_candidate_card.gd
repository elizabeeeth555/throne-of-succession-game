class_name HeroCandidateCard
extends Button
## 英雄選択の候補1人のカード（立ち絵・流派・名前・初期固有カード・初期刻印）。見た目と配置は HeroCandidateCard.tscn、ここは表示内容の反映と選択状態だけ。
## 押された通知は Button の pressed をそのまま使う。選択状態は set_selected で反映する（枠と✓の見た目は Theme の型バリエーション）。

const SCENE_PATH: String = "res://Parts/HeroCandidateCard.tscn"
## 初期固有カードのコスト枠の玉の直径（部品 ManaOrb への指定）。
const _COST_ORB_DIAMETER: float = 14.0

var _hero: Hero = null

@onready var _portrait_placeholder: Control = %PortraitPlaceholder
@onready var _portrait_image: TextureRect = %PortraitImage
@onready var _school_label: Label = %SchoolLabel
@onready var _tick_badge: Control = %TickBadge
@onready var _name_label: Label = %NameLabel
@onready var _card_line: HBoxContainer = %CardLine
@onready var _card_name_label: Label = %CardNameLabel
@onready var _card_description_label: Label = %CardDescriptionLabel
@onready var _seal_description_label: Label = %SealDescriptionLabel


static func create(hero: Hero) -> HeroCandidateCard:
	var card := (load(SCENE_PATH) as PackedScene).instantiate() as HeroCandidateCard
	card._hero = hero
	return card


func _ready() -> void:
	var texture := AssetLibrary.texture(AssetIds.hero_portrait(_hero.appearance))
	_portrait_image.texture = texture
	_portrait_image.visible = texture != null
	_portrait_placeholder.visible = texture == null

	_school_label.text = " %s " % GameText.style(_hero.style)
	_name_label.text = _hero.name

	var kit := HeroLoadout.kit(_hero.style)
	var style_card := _style_card(kit, _hero.style)
	if style_card != null:
		_card_name_label.text = style_card.name
		for slot in style_card.cost:
			_card_line.add_child(ManaOrb.for_slot(slot, _COST_ORB_DIAMETER))
		_card_description_label.text = PlayableText.describe(CardInstance.new(1, style_card, false))
	_seal_description_label.text = InscriptionText.describe(kit.inscription)
	set_selected(false)


## 選択中の見た目（金枠と✓）にするか。
func set_selected(selected: bool) -> void:
	theme_type_variation = &"SelectedCandidateCard" if selected else &"CandidateCard"
	_tick_badge.visible = selected


## 初期デッキのうち、英雄の流派のカード（流派のカードは1枚だけ）。
static func _style_card(kit: StarterKit, style: int) -> CardDefinition:
	for id in kit.deck:
		var definition := CardCatalog.get_definition(id)
		if definition != null and definition.style == style:
			return definition
	push_error("初期デッキに流派のカードがありません：%d" % style)
	return null
