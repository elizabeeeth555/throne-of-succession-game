class_name PendingEffectContext
extends ResolutionContext
## 待機効果のフック（on_damage_taken・on_owner_turn_started）で状態を変えるための操作。有効なのはフックの間だけ。

var _effect: PendingEffect


func _init(p_battle: Battle, p_owner: int, p_effect: PendingEffect) -> void:
	super(p_battle, p_owner)
	_effect = p_effect


## このフックを受けた待機効果を消費して取り除く。既に勝敗が決まっていれば何もしない。フックが終わった後に呼んだ場合はエラーにして何もしない。
func consume() -> void:
	if not _try_begin_operation():
		return
	_battle.remove_pending_effect(actor, _effect)


## 持ち主に待機効果を付ける（元の待機効果から次の段に引き継がれる、別のキーの効果）。
## 同じキーの待機効果が残っていれば付けない（重ならない）。既に勝敗が決まっていれば何もしない。付けたら true。
func add_pending_effect(effect: PendingEffect) -> bool:
	if effect == null:
		push_error("待機効果が指定されていません。")
		return false
	if not _try_begin_operation():
		return false
	return _battle.try_add_pending_effect(actor, effect)
