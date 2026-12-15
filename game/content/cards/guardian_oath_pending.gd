class_name GuardianOathPending
extends PendingEffect
## 守護の誓いの待機効果：持ち主の自ターン中、持ち主がカードを使い、その本体を解決し終えるたびにバリアを得る。
## この効果を付けた使用自身は数えない（付けた使用には反応しない）。バリアの獲得はカード本体ではないので、再帰しない。
## converts_at_turn_end なら、持ち主の自ターン終了時の現バリアの半分（切り捨て）を、バリアを消費せずに通常ダメージとして与える。
## 持ち主の自ターンの終了で失効する。

## 別のカードを使うごとに得るバリア。
var per_play_barrier: int
## 自ターン終了時に現バリアの半分を通常ダメージにするか。
var converts_at_turn_end: bool


func _init(p_per_play_barrier: int = 0, p_converts_at_turn_end: bool = false) -> void:
	per_play_barrier = p_per_play_barrier
	converts_at_turn_end = p_converts_at_turn_end


func key() -> String:
	return PendingEffectKeys.GUARDIAN_OATH


func expiry() -> int:
	return PendingEffectExpiry.OWNER_TURN_END


func on_play_resolved(_usage: Usage, effect_context: PendingEffectContext) -> void:
	effect_context.gain_barrier(per_play_barrier)


func on_owner_turn_ending(effect_context: PendingEffectContext) -> void:
	if not converts_at_turn_end:
		return
	@warning_ignore("integer_division")
	var amount: int = effect_context.owner_barrier() / 2
	if amount > 0:
		effect_context.deal_damage(amount, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)
