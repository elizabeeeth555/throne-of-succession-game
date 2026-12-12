class_name TurnStartedEntry
extends BattleLogEntry
## 陣営の自ターンが始まった。

## 自ターンが始まった陣営。
var side: int
## 英雄の自ターンの番号（敵の自ターンは、直前の英雄の自ターンと同じ番号）。
var turn: int
## プールから持ち越して使えるようになったマナ。
var carried: Array[Mana]
## 自ターン開始で引いたマナ（待機効果による追加抽選分を含む）。
var drawn: Array[Mana]


func _init(p_side: int, p_turn: int, p_carried: Array[Mana], p_drawn: Array[Mana]) -> void:
	side = p_side
	turn = p_turn
	carried = p_carried
	drawn = p_drawn
