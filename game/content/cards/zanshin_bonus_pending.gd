class_name ZanshinBonusPending
extends PendingEffect
## 残心の2段目：持ち主の次の自ターンの最初の、基礎値が正の直接ダメージ1件に bonus を加算（加算の段）して消費する。
## 次の自ターンの終了で失効する。残心とは別のキーで、同名の判定に含めない。

## 加算する量。
var bonus: int


func _init(p_bonus: int = 0) -> void:
	bonus = p_bonus


func key() -> String:
	return PendingEffectKeys.ZANSHIN_BONUS


func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_END


func modify_outgoing(value: OutgoingValue) -> OutgoingModification:
	if value.kind == OutgoingValueKind.DAMAGE and value.body != null and value.base_amount > 0 and value.damage != null and value.damage.is_direct():
		return OutgoingModification.new(bonus, true)
	return OutgoingModification.none()
