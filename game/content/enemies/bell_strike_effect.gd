class_name BellStrikeEffect
extends CardEffect
## 灰鐘の司祭の固有行動「撃鐘」の効果：相手に、基礎ダメージ＋蓄力×蓄力あたりのダメージの、直接・通常のダメージを与える（6/18/30/42）。
## 解決後に蓄力を0にするのは、司祭の状態（BellRitualPending）が行う。

## 蓄力0のときのダメージ。
var base_damage: int
## 蓄力1あたりの追加ダメージ。
var damage_per_charge: int


## ダメージが負、または基礎ダメージが1未満なら push_error して null を返す。
static func create(p_base_damage: int, p_damage_per_charge: int) -> BellStrikeEffect:
	if p_base_damage < 1 or p_damage_per_charge < 0:
		push_error("ダメージの値が不正です：%d, %d" % [p_base_damage, p_damage_per_charge])
		return null
	var effect := BellStrikeEffect.new()
	effect.base_damage = p_base_damage
	effect.damage_per_charge = p_damage_per_charge
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	context.deal_damage(base_damage + damage_per_charge * BellRitualPending.charge_of(usage.user), DamageOrigin.DIRECT, DamageMitigation.NORMAL)
