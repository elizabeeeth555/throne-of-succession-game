class_name RewardOffer
extends RefCounted
## 提示中のカード候補（戦闘の勝利報酬、またはカード獲得イベントで確定した候補）。種類IDだけで表し、強化済みの候補はない。
## 保存しない（報酬選択中・イベント中の途中保存はしない。M4-RUN-004）。

## 出どころ（RewardSource）。
var source: int
## 勝利報酬で受け取った通貨（表示用。戦闘の勝利時にすでに所持金へ加えてある）。カード獲得イベントでは0。
var gold: int
## カード獲得イベントで指定した流派（CardStyle）。勝利報酬では -1。
var style: int
## 提示するカードの種類ID（提示順。最大 RewardRules.SLOTS 個）。読み取り専用。
var cards: Array[String]


func _init(p_source: int = RewardSource.NORMAL_BATTLE, p_gold: int = 0, p_style: int = -1, p_cards: Array[String] = []) -> void:
	source = p_source
	gold = p_gold
	style = p_style
	cards = p_cards.duplicate()
	cards.make_read_only()
