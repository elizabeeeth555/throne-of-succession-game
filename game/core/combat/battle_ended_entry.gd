class_name BattleEndedEntry
extends BattleLogEntry
## 決着した。

## 勝者。
var winner: int


func _init(p_winner: int) -> void:
	winner = p_winner
