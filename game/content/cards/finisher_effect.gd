class_name FinisherEffect
extends CardEffect
## 終撃：直接ダメージを与える。基礎値は、固定値に、この自ターンに使用前に使った別のカードの枚数×増分を足した値（基礎合計）。

## 固定の基礎値（通常, 強化後）。
var base: Upgradable
## 使用前に使った別のカード1枚あたりの増分。
var per_card: int


## 負の値があれば push_error して null を返す。
static func create(p_base: Upgradable, p_per_card: int) -> FinisherEffect:
	if p_base.normal < 0 or p_base.upgraded < 0 or p_per_card < 0:
		push_error("負の値は指定できません。")
		return null
	var effect := FinisherEffect.new()
	effect.base = p_base
	effect.per_card = p_per_card
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	# 履歴の最後は今の使用なので、使用前の別のカードの枚数はそれを除いた数。
	var before: int = usage.user.turn_record.plays.size() - 1
	context.deal_damage(base.get_value(usage.used.is_upgraded) + per_card * before, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
