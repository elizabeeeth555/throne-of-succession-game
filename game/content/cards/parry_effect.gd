class_name ParryEffect
extends CardEffect
## 受け流し：即時効果のバリアを得て、直後の相手ターンの直接攻撃を監視する待機効果（ParryWatchPending）を付ける。
## 監視が残っていても使え、バリアだけを得る。

## 即時に得るバリア（通常, 強化後）。
var barrier: Upgradable


## 正でない値があれば push_error して null を返す（バリアは即時効果なので、0では「即時効果を持つ」という宣言と食い違う）。
static func create(p_barrier: Upgradable) -> ParryEffect:
	if p_barrier.normal <= 0 or p_barrier.upgraded <= 0:
		push_error("正の値を指定します。")
		return null
	var effect := ParryEffect.new()
	effect.barrier = p_barrier
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	context.gain_barrier(barrier.get_value(usage.used.is_upgraded))
	context.add_pending_effect(ParryWatchPending.new())


func declares_pending_effect() -> bool:
	return true


func pending_effect_key() -> String:
	return PendingEffectKeys.PARRY_WATCH


func has_immediate_effect() -> bool:
	return true
