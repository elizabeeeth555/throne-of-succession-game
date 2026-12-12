class_name ManaKind
extends RefCounted
## 支払いで区別するマナの種類（色と持ち越しか）。個体IDは区別しない。

var color: int
var is_carried: bool


func _init(p_color: int = ManaColor.RED, p_is_carried: bool = false) -> void:
	color = p_color
	is_carried = p_is_carried


static func of(mana: Mana) -> ManaKind:
	return ManaKind.new(mana.color, mana.is_carried)


func equals(other: ManaKind) -> bool:
	return other != null and color == other.color and is_carried == other.is_carried


## 色→持ち越しの順の大小（-1・0・1）。並びを決めるために使う。
func compare_to(other: ManaKind) -> int:
	if color != other.color:
		return -1 if color < other.color else 1
	if is_carried != other.is_carried:
		return 1 if is_carried else -1
	return 0


func _to_string() -> String:
	return "ManaKind(%s, %s)" % [ManaColor.to_name(color), is_carried]
