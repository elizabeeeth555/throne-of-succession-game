class_name HeroLooks
extends RefCounted
## 英雄の名前・容姿の抽選のもと。容姿は素材を引くキーで、性能には影響しない。
## 3人の候補が同じ名前・同じ容姿にならないよう、どちらも候補の人数以上の異なる値を持つ。

var names: Array[String]
var appearances: Array[String]


## 名前・容姿のどちらかが空白だけの値を含む、重複する、または候補の人数より少ない場合は、push_error して null を返す。
static func create(p_names: Array[String], p_appearances: Array[String]) -> HeroLooks:
	if not _check(p_names, "names") or not _check(p_appearances, "appearances"):
		return null
	var looks := HeroLooks.new()
	looks.names = p_names.duplicate()
	looks.names.make_read_only()
	looks.appearances = p_appearances.duplicate()
	looks.appearances.make_read_only()
	return looks


static func _check(values: Array[String], label: String) -> bool:
	for value in values:
		if value.strip_edges().is_empty():
			push_error("空の値があります：%s" % label)
			return false
	var distinct: Dictionary = {}
	for value in values:
		distinct[value] = true
	if distinct.size() != values.size():
		push_error("同じ値が重複しています：%s" % label)
		return false
	if values.size() < HeroSelection.STYLES.size():
		push_error("候補の人数（%d）以上の値が必要です：%s" % [HeroSelection.STYLES.size(), label])
		return false
	return true
