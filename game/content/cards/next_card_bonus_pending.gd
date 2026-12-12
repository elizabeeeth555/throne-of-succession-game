class_name NextCardBonusPending
extends PendingEffect
## 次のカードへの加算の待機効果：持ち主の次のカード1枚の本体が出す正のダメージ・バリアに bonus を足す（加算の段）。
## 値を出したかによらず、次のカード1枚の解決で消費する。使わなければ持ち主の次の自ターン開始で失効する。

## 足す量。
var bonus: int
var _key: String


func _init(p_key: String = "", p_bonus: int = 0) -> void:
	_key = p_key
	bonus = p_bonus


func key() -> String:
	return _key


func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_START


# 消費は使用の解決後に is_consumed_by で行うので、ここでは消費しない（同じカードのダメージとバリアの両方に足すため）。
func modify_outgoing(value: OutgoingValue) -> OutgoingModification:
	if value.body != null and value.base_amount > 0:
		return OutgoingModification.new(bonus, false)
	return OutgoingModification.none()


func is_consumed_by(_usage: Usage) -> bool:
	return true
