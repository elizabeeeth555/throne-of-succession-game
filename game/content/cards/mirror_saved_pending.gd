class_name MirrorSavedPending
extends PendingEffect
## 鏡界の2段目：持ち主の次の自ターンの最初の攻撃カードの、基礎値が正の直接ダメージ1件に、保存した量を加算（加算の段）して消費する。
## 次の自ターンの終了で失効する。鏡界とは別のキーで、同名の判定に含めない。

## 保存した量。
var saved: int


func _init(p_saved: int = 0) -> void:
	saved = p_saved


func key() -> String:
	return PendingEffectKeys.MIRROR_SAVED


func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_END


func modify_outgoing(value: OutgoingValue) -> OutgoingModification:
	if value.kind == OutgoingValueKind.DAMAGE and value.body != null and value.body.used.kind == CardKind.ATTACK \
			and value.base_amount > 0 and value.damage != null and value.damage.is_direct():
		return OutgoingModification.new(saved, true)
	return OutgoingModification.none()
