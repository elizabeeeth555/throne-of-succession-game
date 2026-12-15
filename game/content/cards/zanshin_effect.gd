class_name ZanshinEffect
extends CardEffect
## 残心：迎撃の待機効果が付いている間だけ使える。即時効果を持たず、待機効果（ZanshinPending）だけを付ける。
## 直後の敵ターンの終了時の迎撃の残りの反撃量を、次の自ターンの最初の正の直接ダメージへの加算に引き継ぐ（強化後はさらに加算する）。

## 残りの反撃量にさらに足す量（通常, 強化後）。
var extra: Upgradable


## 負の値があれば push_error して null を返す。
static func create(p_extra: Upgradable) -> ZanshinEffect:
	if p_extra.normal < 0 or p_extra.upgraded < 0:
		push_error("負の値は指定できません。")
		return null
	var effect := ZanshinEffect.new()
	effect.extra = p_extra
	return effect


func find_error(usage: Usage) -> String:
	if usage.choice != null:
		return "選択を受け付けません。"
	return "" if usage.user.has_pending_effect(PendingEffectKeys.INTERCEPT) else "迎撃の待機中だけ使えます。"


func resolve(usage: Usage, context: EffectContext) -> void:
	context.add_pending_effect(ZanshinPending.new(extra.get_value(usage.used.is_upgraded)))


func declares_pending_effect() -> bool:
	return true


func pending_effect_key() -> String:
	return PendingEffectKeys.ZANSHIN


func has_immediate_effect() -> bool:
	return false
