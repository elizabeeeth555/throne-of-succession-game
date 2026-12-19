class_name KingInfoDialog
extends Control
## 王の情報（M4-MAP-002）：マップの王のマスから開く閲覧専用のモーダル。名前・王立ち絵・デッキと強化・袋と強化・刻印を出す。
## HP・固有能力（特性）・袋の抽選順は事前に出さない。ここから移動・戦闘開始はしない（王戦は王門の支度場から進む）。
## 暗幕が背景の操作を受け止める。「閉じる」は自分で閉じる。見た目と配置は KingInfoDialog.tscn、ここは表示内容の反映だけ。

const SCENE_PATH: String = "res://Dialogs/KingInfoDialog.tscn"

var _king_id: String = ""
var _king_name: String = ""
var _setup: CombatantSetup = null

@onready var _portrait: ArtFrame = %Portrait
@onready var _name_label: Label = %NameLabel
@onready var _deck_row: HBoxContainer = %DeckRow
@onready var _card_upgrade_label: Label = %CardUpgradeLabel
@onready var _bag_label: Label = %BagLabel
@onready var _bag_enhancement_label: Label = %BagEnhancementLabel
@onready var _inscription_label: Label = %InscriptionLabel
@onready var _close_button: Button = %CloseButton


## king_id は敵ID（立ち絵の素材を引く）、king_name は表示名、setup は王の戦闘開始時の条件（デッキ・袋・刻印を読む。HP・特性は出さない）。
static func create(king_id: String, king_name: String, setup: CombatantSetup) -> KingInfoDialog:
	var dialog := (load(SCENE_PATH) as PackedScene).instantiate() as KingInfoDialog
	dialog._king_id = king_id
	dialog._king_name = king_name
	dialog._setup = setup
	return dialog


func _ready() -> void:
	_portrait.show_art(AssetIds.portrait(_king_id), "王立ち絵")
	_name_label.text = _king_name

	var cards := deck_of(_setup)
	var upgraded: int = 0
	for card in cards:
		# 閲覧専用なので押せない部品として並べる（見た目は通常のカードと同じ）。
		# 選択肢ではないので減光しない：押せなくするのは、部品の _ready（ChoiceState で未選択に揃える）が済んでから。
		var button := RewardCardButton.create_owned(card)
		_deck_row.add_child(button)
		button.disabled = true
		if card.is_upgraded:
			upgraded += 1
	_card_upgrade_label.text = "カード強化　%s" % ("なし" if upgraded == 0 else "%d枚（＋）" % upgraded)

	_bag_label.text = bag_text(_setup.bag_composition)
	# 敵の袋は色だけの構成で、強化マナを持たない。
	_bag_enhancement_label.text = "強化マナ　なし"
	_inscription_label.text = inscription_text(_setup.inscription)
	# queue_free は押されたボタンの処理が終わってから解放する。
	_close_button.pressed.connect(queue_free)


## 王のデッキ（常時保持する手札のカード。並べた順）。
static func deck_of(setup: CombatantSetup) -> Array[CardInstance]:
	var cards: Array[CardInstance] = []
	for playable in setup.playables:
		if playable is CardInstance:
			cards.append(playable as CardInstance)
	return cards


## 袋の個数と色ごとの内訳（例：「9個　赤3・青3・黄3」）。抽選順は出さない。
static func bag_text(composition: Array[int]) -> String:
	var parts := PackedStringArray()
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW, ManaColor.WHITE]:
		var count: int = composition.count(color)
		if count > 0:
			parts.append("%s%d" % [GameText.color(color), count])
	return "%d個　%s" % [composition.size(), "・".join(parts)]


## 刻印の文。持たなければ「なし」。
static func inscription_text(inscription: CombatInscription) -> String:
	if inscription == null:
		return "なし"
	if inscription.source is Inscription and InscriptionText.can_describe(inscription.source as Inscription):
		return InscriptionText.describe(inscription.source as Inscription)
	return "あり"
