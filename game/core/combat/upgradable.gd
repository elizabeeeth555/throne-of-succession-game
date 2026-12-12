class_name Upgradable
extends RefCounted
## 強化で変わる値の組（通常, 強化後）。SPECが強化後を絶対値で書いているので、差分ではなく両方の値を持つ。

var normal: Variant
var upgraded: Variant


func _init(p_normal: Variant = null, p_upgraded: Variant = null) -> void:
	normal = p_normal
	upgraded = p_upgraded


func get_value(is_upgraded: bool) -> Variant:
	return upgraded if is_upgraded else normal
