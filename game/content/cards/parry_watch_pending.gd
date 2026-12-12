class_name ParryWatchPending
extends PendingEffect
## 受け流しの監視：直後の相手ターンに、相手の直接攻撃（固有攻撃を含む。爆弾・強化マナ・刻印などは除く）を1以上吸収したら、
## 次の自ターンの追加抽選の権利（ParryExtraDrawPending）に引き継いで消費する。


func key() -> String:
	return PendingEffectKeys.PARRY_WATCH


func expiry() -> int:
	return PendingEffectExpiry.NEXT_OPPONENT_TURN_END


func on_damage_taken(context: DamageContext, result: DamageResult, effect_context: PendingEffectContext) -> void:
	# 直接ダメージ（is_direct）ではなく直接攻撃（is_direct_attack）を見る。吸収はバリアが削られた量。
	if context.source == effect_context.actor or not context.is_direct_attack() or result.barrier_damage < 1:
		return
	effect_context.add_pending_effect(ParryExtraDrawPending.new())
	effect_context.consume()
