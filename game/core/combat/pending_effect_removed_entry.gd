class_name PendingEffectRemovedEntry
extends BattleLogEntry
## 陣営の待機効果が消えた（消費・失効）。

var owner_side: int
var effect: PendingEffect


func _init(p_owner_side: int, p_effect: PendingEffect) -> void:
	owner_side = p_owner_side
	effect = p_effect
