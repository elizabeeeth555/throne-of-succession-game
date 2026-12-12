class_name AmplifyEffect
extends CardEffect
## 増幅：黄＋任意1を異なる実マナ2個で支払い、次の正の直接ダメージの基礎値に倍率をかける待機効果（AmplifyPending）だけを付ける。
## 即時効果は持たない。未消費の増幅が残っている間は使えない（二重付与しない）。基本補助とは別名の待機効果なので併用できる。

## 次の正の直接ダメージの基礎値にかける倍率（百分率。通常, 強化後。150 なら1.5倍）。
var multiplier_percent: Upgradable


## 負の値があれば push_error して null を返す。
static func create(p_multiplier_percent: Upgradable) -> AmplifyEffect:
	if p_multiplier_percent.normal < 0 or p_multiplier_percent.upgraded < 0:
		push_error("負の値は指定できません。")
		return null
	var effect := AmplifyEffect.new()
	effect.multiplier_percent = p_multiplier_percent
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	context.add_pending_effect(AmplifyPending.new(multiplier_percent.get_value(usage.used.is_upgraded)))


func declares_pending_effect() -> bool:
	return true


func pending_effect_key() -> String:
	return PendingEffectKeys.AMPLIFY


func has_immediate_effect() -> bool:
	return false
