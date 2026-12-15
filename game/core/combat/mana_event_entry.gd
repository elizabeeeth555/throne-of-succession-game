class_name ManaEventEntry
extends BattleLogEntry
## 特殊マナ・袋改変で起きたこと（爆弾の設置・爆発、白化、再編、調律、強化マナの発動）。Battle の記録（ManaEvent）をそのまま持つ。

var event: ManaEvent


func _init(p_event: ManaEvent = null) -> void:
	event = p_event
