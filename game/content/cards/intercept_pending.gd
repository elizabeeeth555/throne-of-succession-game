class_name InterceptPending
extends PendingEffect
## 迎撃の待機効果：持ち主が相手の直接攻撃（固有攻撃を含む。爆弾・強化マナ・刻印などは除く）で吸収した量を、
## 敵のバリアを無視して相手へ反撃する。反撃量の累計は上限まで。持ち主の次の自ターン開始で失効する。
## 反撃は本体によらない独立のダメージなので直接攻撃にならず、反撃への反応（再帰）は起きない。
## 反撃のたびに、残りの反撃量を減らした同じ効果へ付け替える（効果は書き換えない値として扱う）。

## 反撃量の累計の上限。
var cap: int
## 反撃した量の累計。
var countered: int


func _init(p_cap: int = 0, p_countered: int = 0) -> void:
	cap = p_cap
	countered = p_countered


## まだ反撃できる量。
func remaining() -> int:
	return maxi(0, cap - countered)


func key() -> String:
	return PendingEffectKeys.INTERCEPT


func on_damage_taken(context: DamageContext, result: DamageResult, effect_context: PendingEffectContext) -> void:
	if context.source == effect_context.actor or not context.is_direct_attack() or result.barrier_damage < 1:
		return
	var amount: int = mini(result.barrier_damage, remaining())
	if amount < 1:
		return
	effect_context.replace(InterceptPending.new(cap, countered + amount))
	effect_context.deal_damage(amount, DamageOrigin.INDEPENDENT, DamageMitigation.IGNORE_BARRIER)
