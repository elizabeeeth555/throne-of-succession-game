class_name GuardianOathEffect
extends CardEffect
## 守護の誓い（レア）：即時効果のバリアを得て、自ターン中、以後に別のカードを使うごとにバリアを得る待機効果（GuardianOathPending）を付ける。
## 待機効果が残っていても使え、バリアだけを得る。強化後は、自ターン終了時の現バリアの半分（切り捨て）を通常ダメージとして与える。

## 即時に得るバリア。
var barrier: int
## 以後に別のカードを使うごとに得るバリア。
var per_play_barrier: int
## 自ターン終了時の現バリアを通常ダメージに変える（強化後のみ）。
var converts_at_turn_end: Upgradable


## 正でない値があれば push_error して null を返す。
static func create(p_barrier: int, p_per_play_barrier: int, p_converts_at_turn_end: Upgradable) -> GuardianOathEffect:
	if p_barrier <= 0 or p_per_play_barrier <= 0:
		push_error("正の値を指定します。")
		return null
	var effect := GuardianOathEffect.new()
	effect.barrier = p_barrier
	effect.per_play_barrier = p_per_play_barrier
	effect.converts_at_turn_end = p_converts_at_turn_end
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	context.gain_barrier(barrier)
	context.add_pending_effect(GuardianOathPending.new(per_play_barrier, converts_at_turn_end.get_value(usage.used.is_upgraded)))


func declares_pending_effect() -> bool:
	return true


func pending_effect_key() -> String:
	return PendingEffectKeys.GUARDIAN_OATH


func has_immediate_effect() -> bool:
	return true
