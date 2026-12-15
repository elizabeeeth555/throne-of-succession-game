class_name WarfireEffect
extends CardEffect
## 戦火（レア）：即時効果を持たず、自ターン中、以後の攻撃カードの直接ダメージに加算する待機効果（WarfirePending）だけを付ける。重ならない。
## 強化後は、攻撃カードを使うごとに次の加算が増える。

## 加算する量。
var bonus: int
## 強化後に、攻撃カードを使うごとに増える量。
var growth: Upgradable


## 負の値があれば push_error して null を返す。
static func create(p_bonus: int, p_growth: Upgradable) -> WarfireEffect:
	if p_bonus < 0 or p_growth.normal < 0 or p_growth.upgraded < 0:
		push_error("負の値は指定できません。")
		return null
	var effect := WarfireEffect.new()
	effect.bonus = p_bonus
	effect.growth = p_growth
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	context.add_pending_effect(WarfirePending.new(bonus, growth.get_value(usage.used.is_upgraded)))


func declares_pending_effect() -> bool:
	return true


func pending_effect_key() -> String:
	return PendingEffectKeys.WARFIRE


func has_immediate_effect() -> bool:
	return false
