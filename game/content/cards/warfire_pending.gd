class_name WarfirePending
extends PendingEffect
## 戦火の待機効果：持ち主の自ターン中、攻撃カードの本体が出す、基礎値が正の直接ダメージに bonus を加算する（加算の段。消費しない）。
## 持ち主の自ターンの終了で失効する。growth が正なら、持ち主が攻撃カードを使い終えるたびに bonus を growth だけ増やした効果へ付け替える。

## 加算する量。
var bonus: int
## 攻撃カードを使うごとに増える量。
var growth: int


func _init(p_bonus: int = 0, p_growth: int = 0) -> void:
	bonus = p_bonus
	growth = p_growth


func key() -> String:
	return PendingEffectKeys.WARFIRE


func expiry() -> int:
	return PendingEffectExpiry.OWNER_TURN_END


func modify_outgoing(value: OutgoingValue) -> OutgoingModification:
	if value.kind == OutgoingValueKind.DAMAGE and value.body != null and value.body.used.kind == CardKind.ATTACK \
			and value.base_amount > 0 and value.damage != null and value.damage.is_direct():
		return OutgoingModification.new(bonus, false)
	return OutgoingModification.none()


func on_play_resolved(usage: Usage, effect_context: PendingEffectContext) -> void:
	if growth > 0 and usage.used.kind == CardKind.ATTACK:
		effect_context.replace(WarfirePending.new(bonus + growth, growth))
