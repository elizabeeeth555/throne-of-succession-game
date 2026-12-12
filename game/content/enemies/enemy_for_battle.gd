class_name EnemyForBattle
extends RefCounted
## マップの敵が戦闘で実際に使う定義と、それが代えた定義か。

var definition: EnemyDefinition
## 戦闘での定義がまだなく、別の敵の定義で代えたか。
var is_substitute: bool


func _init(p_definition: EnemyDefinition = null, p_is_substitute: bool = false) -> void:
	definition = p_definition
	is_substitute = p_is_substitute
