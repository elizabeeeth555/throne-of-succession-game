class_name FixedEffect
extends CardEffect
## 数値だけのカード・固有行動の共通効果：相手に直接・通常のダメージを与え、自分がバリアを得る（0の値は適用しない）。
## 固有の選択も、固有の合法性の条件も持たない。

## 相手に与える直接・通常のダメージ（通常, 強化後）。
var damage: Upgradable
## 自分が得るバリア（通常, 強化後）。
var barrier: Upgradable


## 負の値があれば push_error して null を返す。指定しない値は0（Upgradable.new(0, 0)）。
static func create(p_damage: Upgradable = null, p_barrier: Upgradable = null) -> FixedEffect:
	var effect := FixedEffect.new()
	effect.damage = p_damage if p_damage != null else Upgradable.new(0, 0)
	effect.barrier = p_barrier if p_barrier != null else Upgradable.new(0, 0)
	if _is_negative(effect.damage) or _is_negative(effect.barrier):
		push_error("負の値は指定できません。")
		return null
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	# 0の値は適用しない。バリアだけのカードが0のダメージを与えた扱い（履歴・受けたダメージの通知）にならないようにする。
	var upgraded: bool = usage.used.is_upgraded
	var damage_value: int = damage.get_value(upgraded)
	if damage_value > 0:
		context.deal_damage(damage_value, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
	var barrier_value: int = barrier.get_value(upgraded)
	if barrier_value > 0:
		context.gain_barrier(barrier_value)


static func _is_negative(value: Upgradable) -> bool:
	return value.normal < 0 or value.upgraded < 0
