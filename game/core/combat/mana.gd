class_name Mana
extends RefCounted
## 袋から引いた実マナ1個。idは戦闘内で一意で、同じ色でも個体を区別する。

var id: int
var color: int
## 前の自ターンにマナプールへ保存して持ち越した個体なら true。持ち越し分は再保存できない。
var is_carried: bool


func _init(p_id: int = 0, p_color: int = ManaColor.RED, p_is_carried: bool = false) -> void:
	id = p_id
	color = p_color
	is_carried = p_is_carried


func with_carried(p_is_carried: bool) -> Mana:
	return Mana.new(id, color, p_is_carried)


func equals(other: Mana) -> bool:
	return other != null and id == other.id and color == other.color and is_carried == other.is_carried


func _to_string() -> String:
	return "Mana(%d, %s, %s)" % [id, ManaColor.to_name(color), is_carried]
