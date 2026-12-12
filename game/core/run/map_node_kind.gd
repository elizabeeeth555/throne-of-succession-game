class_name MapNodeKind
extends RefCounted
## マスの種類。イベント・施設の中身はそれぞれの画面・処理が扱う。保存形式では名前（"NormalBattle"など）で書く。

enum {
	NORMAL_BATTLE,
	ELITE_BATTLE,
	KING_BATTLE,
	## カード獲得（通常イベント）。
	CARD_ACQUISITION,
	## マナ工房（通常イベント）。
	MANA_WORKSHOP,
	## 刻印工房（通常イベント）。
	INSCRIPTION_WORKSHOP,
	## 行商人。
	MERCHANT,
	## 治癒の泉。
	HEALING_SPRING,
	## 王門の支度場。
	KINGS_GATE,
}

const NAMES: Array[String] = [
	"NormalBattle", "EliteBattle", "KingBattle", "CardAcquisition", "ManaWorkshop",
	"InscriptionWorkshop", "Merchant", "HealingSpring", "KingsGate",
]


static func is_defined(value: int) -> bool:
	return value >= NORMAL_BATTLE and value <= KINGS_GATE


static func to_name(value: int) -> String:
	return NAMES[value]


## 名前から値へ。知らない名前なら -1。
static func from_name(text: String) -> int:
	return NAMES.find(text)
