class_name InterceptEffect
extends CardEffect
## 迎撃：即時効果のバリアを得て、直後の相手ターンに直接攻撃を吸収した分を反撃する待機効果（InterceptPending）を付ける。
## 待機効果が残っていても使え、バリアだけを得る。

## 即時に得るバリア（通常, 強化後）。
var barrier: Upgradable
## 反撃量の累計の上限（通常, 強化後）。
var counter_cap: Upgradable


## 正でない値があれば push_error して null を返す。
static func create(p_barrier: Upgradable, p_counter_cap: Upgradable) -> InterceptEffect:
	if p_barrier.normal <= 0 or p_barrier.upgraded <= 0 or p_counter_cap.normal <= 0 or p_counter_cap.upgraded <= 0:
		push_error("正の値を指定します。")
		return null
	var effect := InterceptEffect.new()
	effect.barrier = p_barrier
	effect.counter_cap = p_counter_cap
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	var upgraded: bool = usage.used.is_upgraded
	context.gain_barrier(barrier.get_value(upgraded))
	context.add_pending_effect(InterceptPending.new(counter_cap.get_value(upgraded)))


func declares_pending_effect() -> bool:
	return true


func pending_effect_key() -> String:
	return PendingEffectKeys.INTERCEPT


func has_immediate_effect() -> bool:
	return true
