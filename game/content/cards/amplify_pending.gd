class_name AmplifyPending
extends PendingEffect
## 増幅の待機効果：持ち主の次のカード・固有行動の本体が出す、基礎値が正の直接ダメージ1件の基礎値に multiplier_percent をかける
## （倍率の段。端数は切り捨て。加算型の強化はその後に足す）。バリアは対象外で、ダメージのないカードでは消費しない。かけた直後に消費する。
## 付けた自ターンから持ち主の次の自ターン終了まで有効で、使い切らなければそこで失効する。

## かける倍率（百分率）。
var multiplier_percent: int


func _init(p_multiplier_percent: int = 100) -> void:
	multiplier_percent = p_multiplier_percent


func key() -> String:
	return PendingEffectKeys.AMPLIFY


func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_END


func modify_outgoing(value: OutgoingValue) -> OutgoingModification:
	if value.kind == OutgoingValueKind.DAMAGE and value.body != null and value.base_amount > 0 and value.damage != null and value.damage.is_direct():
		return OutgoingModification.new(0, true, multiplier_percent)
	return OutgoingModification.none()
