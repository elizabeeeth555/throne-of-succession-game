class_name TraitTriggeredEntry
extends BattleLogEntry
## 陣営の特性が、直前の使用の後に誘発した（PlayRecord.triggered）。

## 特性を持つ陣営。
var side: int
## 誘発した特性。
var trait_instance: CombatantTrait


func _init(p_side: int, p_trait: CombatantTrait) -> void:
	side = p_side
	trait_instance = p_trait
