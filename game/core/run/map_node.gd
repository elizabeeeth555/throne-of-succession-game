class_name MapNode
extends RefCounted
## マス1つ。エリート戦・王戦の敵は入場前に確認できるよう生成時に決める。通常戦の敵は入場時に決める（RunState.move_to）。

var id: MapNodeId
var kind: int
## 敵のID。エリート戦・王戦以外は空文字。
var enemy: String


func _init(p_id: MapNodeId = null, p_kind: int = MapNodeKind.NORMAL_BATTLE, p_enemy: String = "") -> void:
	id = p_id
	kind = p_kind
	enemy = p_enemy


func is_battle() -> bool:
	return kind == MapNodeKind.NORMAL_BATTLE or kind == MapNodeKind.ELITE_BATTLE or kind == MapNodeKind.KING_BATTLE


func equals(other: MapNode) -> bool:
	return other != null and id.equals(other.id) and kind == other.kind and enemy == other.enemy
