class_name RestrainPending
extends PendingEffect
## 牽制の待機効果（敵に付く）：持ち主（敵）の次の自ターン中、敵の本体の各直接攻撃ダメージ（基礎値が正のもの）を REDUCTION 減らす（0未満にはならない）。
## 爆弾など直接攻撃でないダメージは対象外。付いた後の敵の自ターンの終了で失効する。

const REDUCTION: int = 2


func key() -> String:
	return PendingEffectKeys.INSCRIPTION_RESTRAIN


func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_END


func modify_outgoing(value: OutgoingValue) -> OutgoingModification:
	if value.kind == OutgoingValueKind.DAMAGE and value.base_amount > 0 and value.damage != null and value.damage.is_direct_attack():
		return OutgoingModification.new(0, false, null, 0, REDUCTION)
	return OutgoingModification.none()
