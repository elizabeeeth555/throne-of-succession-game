class_name ParryExtraDrawPending
extends PendingEffect
## 受け流しの2段目：次の自ターン開始時、通常の抽選の後に1個追加で引く（当ターン抽選と同じ扱い）。
## 監視とは別のキーで、同名の判定に含めない。


func key() -> String:
	return PendingEffectKeys.PARRY_EXTRA_DRAW


func scheduled_extra_draws() -> int:
	return 1


func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_START


func on_owner_turn_started(effect_context: PendingEffectContext) -> void:
	effect_context.draw_mana()
	effect_context.consume()
