class_name BasicSupportEffect
extends NextCardBonusEffect
## 基本補助：次のカードの正のダメージ・バリアに加算する待機効果（BasicSupportPending）だけを付ける。


## 加算量に負の値があれば push_error して null を返す。
static func create(p_bonus: Upgradable) -> BasicSupportEffect:
	if not is_valid_bonus(p_bonus):
		push_error("負の値は指定できません。")
		return null
	var effect := BasicSupportEffect.new()
	effect.bonus = p_bonus
	return effect


func pending_effect_key() -> String:
	return PendingEffectKeys.BASIC_SUPPORT


func _create_pending(value: int) -> NextCardBonusPending:
	return BasicSupportPending.new(value)
