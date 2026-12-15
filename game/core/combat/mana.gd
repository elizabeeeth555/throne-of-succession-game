class_name Mana
extends RefCounted
## 袋から引いた実マナ1個。idは戦闘内で一意で、同じ色でも個体を区別する。

var id: int
## 面（ManaColor）。赤・青・黄、または三原色が作った白。白は支払い時に指定した1色として1枠を満たし、マナ自体は白のまま。
var color: int
## 前の自ターンにマナプールへ保存して持ち越した個体なら true。持ち越し分は再保存できない。
var is_carried: bool
## 強化（ManaEnhancement）。支払い時に解決する。元の色・保存資格とは独立。
var enhancement: int


func _init(p_id: int = 0, p_color: int = ManaColor.RED, p_is_carried: bool = false, p_enhancement: int = ManaEnhancement.NONE) -> void:
	id = p_id
	color = p_color
	is_carried = p_is_carried
	enhancement = p_enhancement


func with_carried(p_is_carried: bool) -> Mana:
	return Mana.new(id, color, p_is_carried, enhancement)


## 色だけ変えた同じ個体（調律）。持ち越しの資格・強化はそのまま。
func with_color(p_color: int) -> Mana:
	return Mana.new(id, p_color, is_carried, enhancement)


func is_white() -> bool:
	return color == ManaColor.WHITE


func equals(other: Mana) -> bool:
	return other != null and id == other.id and color == other.color and is_carried == other.is_carried and enhancement == other.enhancement


func _to_string() -> String:
	return "Mana(%d, %s, %s, %s)" % [id, ManaColor.to_name(color), is_carried, ManaEnhancement.to_name(enhancement)]
