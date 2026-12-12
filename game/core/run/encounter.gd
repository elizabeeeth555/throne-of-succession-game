class_name Encounter
extends RefCounted
## 入ったマスで確定した内容。中断から再開しても引き直さないよう、入った時点で記録する。

## 入ったマス。
var node: MapNodeId
## 戦闘のマスの敵。戦闘以外のマスでは空文字。
var enemy: String
## そのマスの戦闘・イベントの抽選に使う乱数の種（符号なし64ビットのビット列）。
var seed_value: int


func _init(p_node: MapNodeId = null, p_enemy: String = "", p_seed_value: int = 0) -> void:
	node = p_node
	enemy = p_enemy
	seed_value = p_seed_value


func equals(other: Encounter) -> bool:
	return other != null and node.equals(other.node) and enemy == other.enemy and seed_value == other.seed_value
