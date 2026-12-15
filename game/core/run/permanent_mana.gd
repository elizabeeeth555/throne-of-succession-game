class_name PermanentMana
extends RefCounted
## ランの恒久袋のマナ1個（個体）。戦闘はこの色・強化の並びを補充用構成として新しい袋を作る。
## IDは戦闘中の実マナのID（Mana.id）とは別で、ランの中で一意。強化（ManaEnhancement）は戦闘で支払うたびに発動し、保存の対象になる。

var id: int
var color: int
var enhancement: int


func _init(p_id: int = 0, p_color: int = ManaColor.RED, p_enhancement: int = ManaEnhancement.NONE) -> void:
	id = p_id
	color = p_color
	enhancement = p_enhancement


## 戦闘の袋に入れるときのトークン。
func token() -> int:
	return BagToken.normal(color, enhancement)


func equals(other: PermanentMana) -> bool:
	return other != null and id == other.id and color == other.color and enhancement == other.enhancement
