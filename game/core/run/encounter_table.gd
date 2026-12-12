class_name EncounterTable
extends RefCounted
## マップの戦闘で出る敵の候補。具体的な敵はゲームの中身から渡す。
## 通常敵の候補は区間ごとに持つ：序盤＝01〜04、中盤＝05〜08、終盤＝09〜13（01は first_enemy で固定）。

## 01の通常戦の敵（初戦固定）。
var first_enemy: String
var early: Array[String]
var middle: Array[String]
var late: Array[String]
var elites: Array[String]
var king: String


## IDの指定がない、候補に同じ敵がある、エリートの候補が空、または通常敵の候補が2種類未満の場合は、push_error して null を返す
## （直前の通常戦と同じ敵を除いても候補が残るよう、通常敵は区間ごとに2種類以上が必要）。
static func create(p_first_enemy: String, p_early: Array[String], p_middle: Array[String], p_late: Array[String], p_elites: Array[String], p_king: String) -> EncounterTable:
	if p_first_enemy == "" or p_king == "":
		push_error("敵のIDが指定されていません。")
		return null
	var checks: Array = [[p_early, 2, "early"], [p_middle, 2, "middle"], [p_late, 2, "late"], [p_elites, 1, "elites"]]
	for check in checks:
		var error: String = _candidates_error(check[0], check[1], check[2])
		if error != "":
			push_error(error)
			return null
	var table := EncounterTable.new()
	table.first_enemy = p_first_enemy
	table.king = p_king
	table.early = _frozen(p_early)
	table.middle = _frozen(p_middle)
	table.late = _frozen(p_late)
	table.elites = _frozen(p_elites)
	return table


## その行（01〜13）の通常戦の候補。範囲外なら push_error して空。
func normal_candidates(row: int) -> Array[String]:
	if row >= 1 and row <= 4:
		return early
	if row >= 5 and row <= 8:
		return middle
	if row >= 9 and row <= RunMap.LAST_ROW:
		return late
	push_error("通常戦の行は1〜%dです：%d" % [RunMap.LAST_ROW, row])
	var none: Array[String] = []
	return none


static func _candidates_error(candidates: Array[String], min_count: int, label: String) -> String:
	if candidates.has(""):
		return "敵のIDが指定されていない候補があります：%s" % label
	var distinct: Dictionary = {}
	for id in candidates:
		distinct[id] = true
	if distinct.size() != candidates.size():
		return "候補に同じ敵があります：%s" % label
	if candidates.size() < min_count:
		return "候補は%d種類以上が必要です（%d種類が指定されました）：%s" % [min_count, candidates.size(), label]
	return ""


static func _frozen(candidates: Array[String]) -> Array[String]:
	var copy: Array[String] = candidates.duplicate()
	copy.make_read_only()
	return copy
