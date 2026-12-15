class_name RefluxPending
extends PendingEffect
## 還流の待機効果：持ち主が次に使うカードの支払いに実際に使った実マナ（追加の支払いを含む）から1個を選んで、使えるマナへ返却する。
## 返却したマナは、持ち越しの資格・強化など元の性質を保つ。次のカード1枚の解決で消費する。持ち主の次の自ターン終了で失効する。
## 点火と同じ個体を二重に返却しない（先に返却した方だけが戻る）。別の個体なら両方返却できる。


func key() -> String:
	return PendingEffectKeys.INSCRIPTION_REFLUX


func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_END


func choice_prompt(usage: Usage) -> ChoicePrompt:
	if usage.paid.is_empty():
		return null
	return ChoicePrompt.new(ChoicePromptKind.RETURN_PAID_MANA, usage.paid.duplicate())


func on_play_resolved(usage: Usage, effect_context: PendingEffectContext) -> void:
	if not usage.pending_choices.has(key()):
		return
	var id: int = usage.pending_choices[key()]
	for mana in usage.paid:
		if mana.id == id:
			effect_context.return_mana(mana)
			return


func is_consumed_by(_usage: Usage) -> bool:
	return true
