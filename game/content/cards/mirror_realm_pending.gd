class_name MirrorRealmPending
extends PendingEffect
## 鏡界の1段目：直後の敵ターンの最初の直接攻撃を、全量無効にする（バリアもHPも削らず、迎撃・受け流しの吸収の反応も起きない）。
## 無効にしたらここで消費し、無効にした量（上限まで）を2段目（MirrorSavedPending）に引き継ぐ。
## 爆弾・刻印・強化マナなどの独立のダメージは対象外。持ち主の次の自ターン開始で失効する。

## 保存の上限。負は上限なし。
var cap: int


func _init(p_cap: int = 0) -> void:
	cap = p_cap


func key() -> String:
	return PendingEffectKeys.MIRROR_REALM


func nullifies_damage(context: DamageContext, _body: Usage = null) -> bool:
	return context.is_direct_attack()


func on_damage_taken(context: DamageContext, result: DamageResult, effect_context: PendingEffectContext) -> void:
	if context.source == effect_context.actor or not context.is_direct_attack():
		return
	effect_context.consume()
	var saved: int = result.nullified if cap < 0 else mini(result.nullified, cap)
	if saved > 0:
		effect_context.add_pending_effect(MirrorSavedPending.new(saved))
