class_name PermanentMana
extends RefCounted
## ランの恒久袋のマナ1個（個体）。戦闘はこの色の並びを補充用構成として新しい袋を作る。
## IDは戦闘中の実マナのID（Mana.id）とは別で、ランの中で一意。

var id: int
var color: int


func _init(p_id: int = 0, p_color: int = ManaColor.RED) -> void:
	id = p_id
	color = p_color


func equals(other: PermanentMana) -> bool:
	return other != null and id == other.id and color == other.color
