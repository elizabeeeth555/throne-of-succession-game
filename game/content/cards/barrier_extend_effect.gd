class_name BarrierExtendEffect
extends CardEffect
## 結界展延：即時効果のバリアを得て、直後の敵ターン終了時の残バリアを次の自ターンへ1回持ち越す待機効果（BarrierCarryPending）を付ける。
## 待機効果が残っていても使え、バリアだけを得る。

## 即時に得るバリア（通常, 強化後）。
var barrier: Upgradable


## 正でない値があれば push_error して null を返す。
static func create(p_barrier: Upgradable) -> BarrierExtendEffect:
	if p_barrier.normal <= 0 or p_barrier.upgraded <= 0:
		push_error("正の値を指定します。")
		return null
	var effect := BarrierExtendEffect.new()
	effect.barrier = p_barrier
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	context.gain_barrier(barrier.get_value(usage.used.is_upgraded))
	context.add_pending_effect(BarrierCarryPending.new())


func declares_pending_effect() -> bool:
	return true


func pending_effect_key() -> String:
	return PendingEffectKeys.BARRIER_CARRY


func has_immediate_effect() -> bool:
	return true
