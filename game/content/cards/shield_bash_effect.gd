class_name ShieldBashEffect
extends CardEffect
## 盾打：基礎値に、現在のバリアの半分（切り捨て）を加えた直接ダメージを与える。基礎合計には上限がある。バリアは消費しない。

## 基礎のダメージ（通常, 強化後）。
var damage: Upgradable
## 基礎合計の上限（通常, 強化後）。
var cap: Upgradable


## 負の値があれば push_error して null を返す。
static func create(p_damage: Upgradable, p_cap: Upgradable) -> ShieldBashEffect:
	if p_damage.normal < 0 or p_damage.upgraded < 0 or p_cap.normal < 0 or p_cap.upgraded < 0:
		push_error("負の値は指定できません。")
		return null
	var effect := ShieldBashEffect.new()
	effect.damage = p_damage
	effect.cap = p_cap
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	var upgraded: bool = usage.used.is_upgraded
	@warning_ignore("integer_division")
	var total: int = damage.get_value(upgraded) + usage.user.barrier / 2
	context.deal_damage(mini(total, cap.get_value(upgraded)), DamageOrigin.DIRECT, DamageMitigation.NORMAL)
