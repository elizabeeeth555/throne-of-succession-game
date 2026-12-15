class_name PiercePending
extends PendingEffect
## 穿孔の待機効果：持ち主が次に使う攻撃カードの本体の直接ダメージ（基礎値が正の通常ダメージ）のうち、最大 PIERCING をバリアに吸収させずHPへ通す。
## 総量は増やさない。最初のダメージ1件で消費するので、1回の使用で通すのは最大 PIERCING まで。攻撃カードを使わなければ消費しない。
## 持ち主の次の自ターン終了で失効する。

const PIERCING: int = 5


func key() -> String:
	return PendingEffectKeys.INSCRIPTION_PIERCE


func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_END


func modify_outgoing(value: OutgoingValue) -> OutgoingModification:
	if value.kind == OutgoingValueKind.DAMAGE and value.body != null and value.body.used.kind == CardKind.ATTACK \
			and value.base_amount > 0 and value.damage != null and value.damage.is_direct() and value.damage.mitigation == DamageMitigation.NORMAL:
		return OutgoingModification.new(0, true, null, PIERCING)
	return OutgoingModification.none()


func is_consumed_by(usage: Usage) -> bool:
	return usage.used.kind == CardKind.ATTACK
