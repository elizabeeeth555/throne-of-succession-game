class_name MapNodeId
extends RefCounted
## マスの位置。row は01〜13の番号（王戦は RunMap.KING_ROW）、lane は分岐の枝の番号（0から。分岐していない行は0だけ）。

var row: int
var lane: int


func _init(p_row: int = 0, p_lane: int = 0) -> void:
	row = p_row
	lane = p_lane


func equals(other: MapNodeId) -> bool:
	return other != null and row == other.row and lane == other.lane


## 辞書のキーや比較に使う文字列（"05-1"）。
func key() -> String:
	return "%02d-%d" % [row, lane]


func _to_string() -> String:
	return key()
