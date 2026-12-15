class_name ReflectiveArmorPending
extends PendingEffect
## 黒玻璃の近衛の特性「反照の鎧」の本体：英雄の自ターン最初の攻撃カードの、全直接ダメージを無効にする（バリアもHPも削らない）。
## 戦闘の間ずっと付いている（戦闘開始時に ReflectiveArmorTrait が付ける）。判定は英雄のターン内の履歴だけから行い、状態を持たない。
## 無効にした量（倍率・加算の後、バリア軽減の前の量）は、反照（ReflectionPending）に積む。強化マナ・刻印などの独立のダメージは対象外。


func key() -> String:
	return PendingEffectKeys.REFLECTIVE_ARMOR


func expiry() -> int:
	return PendingEffectExpiry.NEVER


## 英雄の自ターンで最初の攻撃カードの直接ダメージか（履歴に今の使用が入っているので、攻撃カードがちょうど1枚）。
func nullifies_damage(context: DamageContext, body: Usage = null) -> bool:
	if body == null or not context.is_direct_attack() or body.used.kind != CardKind.ATTACK:
		return false
	var attacks: int = 0
	for play in body.user.turn_record.plays:
		if play.kind() == CardKind.ATTACK:
			attacks += 1
	return attacks == 1


func on_damage_taken(context: DamageContext, result: DamageResult, effect_context: PendingEffectContext) -> void:
	# 無効にした量があるのは、この鎧が無効にしたダメージだけ（近衛が受けるダメージを無効にする効果はほかにない）。
	if context.source == effect_context.actor or result.nullified <= 0:
		return
	var existing: PendingEffect = effect_context.find_pending_effect(PendingEffectKeys.REFLECTION)
	if existing == null:
		effect_context.add_pending_effect(ReflectionPending.new(result.nullified))
	else:
		effect_context.replace_other(existing, ReflectionPending.new((existing as ReflectionPending).nullified_total + result.nullified))
