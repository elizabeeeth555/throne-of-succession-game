class_name BarrierReleaseEffect
extends CardEffect
## 護壁解放：使用直前の自分の全バリアを消費し、基礎値にその量を加えた直接ダメージを与える（基礎合計）。バリアが0でも基礎値は与える。

## 基礎のダメージ（通常, 強化後）。
var damage: Upgradable


## 負の値があれば push_error して null を返す。
static func create(p_damage: Upgradable) -> BarrierReleaseEffect:
	if p_damage.normal < 0 or p_damage.upgraded < 0:
		push_error("負の値は指定できません。")
		return null
	var effect := BarrierReleaseEffect.new()
	effect.damage = p_damage
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	var spent: int = context.spend_all_barrier()
	context.deal_damage(damage.get_value(usage.used.is_upgraded) + spent, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
