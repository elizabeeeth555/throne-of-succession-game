class_name IgniteEffect
extends CardEffect
## 点火：直接・通常のダメージを与え、次に使うカードで支払った赤1個を返却する待機効果（IgnitePending）を付ける。
## 待機効果が残っていても使え、ダメージだけを与える。

## 与えるダメージ（通常, 強化後）。
var damage: Upgradable


## 正でない値があれば push_error して null を返す（即時効果なので、0では「即時効果を持つ」という宣言と食い違う）。
static func create(p_damage: Upgradable) -> IgniteEffect:
	if p_damage.normal <= 0 or p_damage.upgraded <= 0:
		push_error("正の値を指定します。")
		return null
	var effect := IgniteEffect.new()
	effect.damage = p_damage
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	context.deal_damage(damage.get_value(usage.used.is_upgraded), DamageOrigin.DIRECT, DamageMitigation.NORMAL)
	context.add_pending_effect(IgnitePending.new())


func declares_pending_effect() -> bool:
	return true


func pending_effect_key() -> String:
	return PendingEffectKeys.IGNITE


func has_immediate_effect() -> bool:
	return true
