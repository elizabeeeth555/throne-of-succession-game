class_name StarterKit
extends RefCounted
## 英雄の流派ごとの初期デッキ（編成順）と初期刻印。具体的なカード・刻印はゲームの中身から渡す。

## 戦闘デッキの枚数。
const DECK_SIZE: int = 5

## 初期デッキの種類ID（編成順）。読み取り専用。
var deck: Array[String]
var inscription: Inscription


## デッキがちょうど DECK_SIZE 枚でない、種類ID・刻印のIDの指定がない場合は、push_error して null を返す。
static func create(p_deck: Array[String], p_inscription: Inscription) -> StarterKit:
	if p_inscription == null:
		push_error("初期刻印が指定されていません。")
		return null
	if p_deck.size() != DECK_SIZE:
		push_error("初期デッキは%d枚です（%d枚が指定されました）。" % [DECK_SIZE, p_deck.size()])
		return null
	if p_deck.has(""):
		push_error("種類IDが指定されていないカードがあります。")
		return null
	if p_inscription.condition == "" or p_inscription.effect == "":
		push_error("刻印の条件または効果のIDが指定されていません。")
		return null
	var kit := StarterKit.new()
	kit.deck = p_deck.duplicate()
	kit.deck.make_read_only()
	kit.inscription = p_inscription
	return kit
