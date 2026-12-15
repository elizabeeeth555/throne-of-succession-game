class_name InscriptionBonusPending
extends NextCardBonusPending
## 刻印が付ける、次のカードへの加算の待機効果。基本補助と同じ仕組みで、期限は持ち主の次の自ターン終了まで。


func _init(p_key: String = "", p_bonus: int = 0) -> void:
	super(p_key, p_bonus)


func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_END
