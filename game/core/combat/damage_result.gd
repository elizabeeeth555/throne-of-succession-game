class_name DamageResult
extends RefCounted
## ダメージ1件を適用した結果。

## バリアを削った量。
var barrier_damage: int
## HPを削った量。HPが0未満にならない分だけ数える。
var hp_damage: int
## 無効化された量。
var nullified: int


func _init(p_barrier_damage: int = 0, p_hp_damage: int = 0, p_nullified: int = 0) -> void:
	barrier_damage = p_barrier_damage
	hp_damage = p_hp_damage
	nullified = p_nullified


func equals(other: DamageResult) -> bool:
	return other != null and barrier_damage == other.barrier_damage and hp_damage == other.hp_damage and nullified == other.nullified


func _to_string() -> String:
	return "DamageResult(%d, %d, %d)" % [barrier_damage, hp_damage, nullified]
