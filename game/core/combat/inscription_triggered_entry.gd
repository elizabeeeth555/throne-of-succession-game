class_name InscriptionTriggeredEntry
extends BattleLogEntry
## 陣営の刻印が、直前の使用の後に発動した（PlayRecord.inscription）。

## 刻印を持つ陣営。
var side: int
## 発動した刻印。
var inscription: CombatInscription


func _init(p_side: int, p_inscription: CombatInscription) -> void:
	side = p_side
	inscription = p_inscription
