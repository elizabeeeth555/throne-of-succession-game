class_name EnemyStepResult
extends RefCounted
## 敵の手番の1手の結果。使った（PLAYED。record に使用の記録）か、自ターンを終えた（TURN_ENDED）か、
## 進められなかった（FAILED。error に理由）か。

enum { PLAYED, TURN_ENDED, FAILED }

var kind: int
var record: PlayRecord
var error: String


func _init(p_kind: int = TURN_ENDED, p_record: PlayRecord = null, p_error: String = "") -> void:
	kind = p_kind
	record = p_record
	error = p_error
