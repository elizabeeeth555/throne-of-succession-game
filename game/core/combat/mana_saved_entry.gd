class_name ManaSavedEntry
extends BattleLogEntry
## 陣営が自ターンを終え、マナをプールに保存した（何も保存しなかった場合も記録する）。

## 自ターンを終えた陣営。
var side: int
## 保存したマナ。
var saved: Array[Mana]


func _init(p_side: int, p_saved: Array[Mana]) -> void:
	side = p_side
	saved = p_saved
