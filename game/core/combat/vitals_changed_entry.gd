class_name VitalsChangedEntry
extends BattleLogEntry
## 陣営のHPかバリアが変わった（ダメージ・バリアの獲得・旧バリアの失効）。

var side: int
var hp_before: int
var hp_after: int
var barrier_before: int
var barrier_after: int


func _init(p_side: int, p_hp_before: int, p_hp_after: int, p_barrier_before: int, p_barrier_after: int) -> void:
	side = p_side
	hp_before = p_hp_before
	hp_after = p_hp_after
	barrier_before = p_barrier_before
	barrier_after = p_barrier_after
