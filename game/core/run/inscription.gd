class_name Inscription
extends RefCounted
## 刻印1つ。1つの条件×効果。同調のように色を指定する条件では condition_color に色を持つ（持たなければ null）。
## 条件の判定と効果の解決は、刻印の効果を実装するときに扱う。

var condition: String
var condition_color: Variant
var effect: String


func _init(p_condition: String = "", p_condition_color: Variant = null, p_effect: String = "") -> void:
	condition = p_condition
	condition_color = p_condition_color
	effect = p_effect


func equals(other: Inscription) -> bool:
	return other != null and condition == other.condition and condition_color == other.condition_color and effect == other.effect
