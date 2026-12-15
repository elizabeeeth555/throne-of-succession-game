class_name ZanshinPending
extends PendingEffect
## 残心の1段目：持ち主の次の自ターン開始のフックで、迎撃の残りの反撃量（＋強化後の加算）を、次の自ターンの最初の正の直接ダメージへの
## 加算（ZanshinBonusPending）に引き継ぐ。迎撃の失効より前のフックなので、直後の敵ターン終了時の値を読める。加算が0なら付けない。

## 残りの反撃量にさらに足す量。
var extra: int


func _init(p_extra: int = 0) -> void:
	extra = p_extra


func key() -> String:
	return PendingEffectKeys.ZANSHIN


func on_owner_turn_started(effect_context: PendingEffectContext) -> void:
	var intercept := effect_context.find_pending_effect(PendingEffectKeys.INTERCEPT) as InterceptPending
	var total: int = extra + (intercept.remaining() if intercept != null else 0)
	if total > 0:
		effect_context.add_pending_effect(ZanshinBonusPending.new(total))
	effect_context.consume()
