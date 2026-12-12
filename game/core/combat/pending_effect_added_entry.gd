class_name PendingEffectAddedEntry
extends BattleLogEntry
## 陣営に待機効果が付いた。

var owner_side: int
var effect: PendingEffect


func _init(p_owner_side: int, p_effect: PendingEffect) -> void:
	owner_side = p_owner_side
	effect = p_effect
