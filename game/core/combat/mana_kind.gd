class_name ManaKind
extends RefCounted
## 支払いで区別するマナの種類（面・持ち越しか・強化・払う色）。個体IDは区別しない。

var color: int
var is_carried: bool
var enhancement: int
## 払う色（赤・青・黄）。白マナは指定した1色、白以外は自分の色。
var paid_as: int
## 実マナの代わりに代償（SubstitutePayment）で払う枠か。そうなら他の項目は意味を持たない（NONE なら実マナ）。
var substitute: int = SubstitutePayment.NONE


func _init(p_color: int = ManaColor.RED, p_is_carried: bool = false, p_enhancement: int = ManaEnhancement.NONE, p_paid_as: int = -1) -> void:
	color = p_color
	is_carried = p_is_carried
	enhancement = p_enhancement
	paid_as = p_color if p_paid_as < 0 else p_paid_as


static func of(mana: Mana) -> ManaKind:
	return ManaKind.new(mana.color, mana.is_carried, mana.enhancement)


## 代償（バリア・ライフ）で払う枠を表す種類。
static func substituted_by(p_substitute: int) -> ManaKind:
	var kind := ManaKind.new()
	kind.substitute = p_substitute
	return kind


## 白マナを、この色として払う種類にする（白以外は同じ種類のまま）。
func paying_as(p_paid_as: int) -> ManaKind:
	return ManaKind.new(color, is_carried, enhancement, p_paid_as)


func equals(other: ManaKind) -> bool:
	return other != null and substitute == other.substitute and color == other.color and is_carried == other.is_carried and enhancement == other.enhancement and paid_as == other.paid_as


## 払う色→面→強化→持ち越しの順の大小（-1・0・1）。並びを決めるために使う。
func compare_to(other: ManaKind) -> int:
	if substitute != other.substitute:
		return -1 if substitute < other.substitute else 1
	if paid_as != other.paid_as:
		return -1 if paid_as < other.paid_as else 1
	if color != other.color:
		return -1 if color < other.color else 1
	if enhancement != other.enhancement:
		return -1 if enhancement < other.enhancement else 1
	if is_carried != other.is_carried:
		return 1 if is_carried else -1
	return 0


func _to_string() -> String:
	if substitute != SubstitutePayment.NONE:
		return "ManaKind(代償 %s)" % SubstitutePayment.to_name(substitute)
	return "ManaKind(%s, %s, %s, as %s)" % [ManaColor.to_name(color), is_carried, ManaEnhancement.to_name(enhancement), ManaColor.to_name(paid_as)]
