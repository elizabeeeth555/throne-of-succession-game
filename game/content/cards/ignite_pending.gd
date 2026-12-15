class_name IgnitePending
extends PendingEffect
## 点火の待機効果：持ち主が次に使うカード1枚の支払いに赤があれば、赤1個を選んで使えるマナへ返却する（支払いに赤がなくても、そのカードで消費する）。
## 持ち主の自ターンの終了で失効する。返却したマナは、持ち越しの資格など元の性質を保つ。


func key() -> String:
	return PendingEffectKeys.IGNITE


func expiry() -> int:
	return PendingEffectExpiry.OWNER_TURN_END


## 次のカードの支払いに赤があるときだけ、その赤から返却する1個を選ばせる。
func choice_prompt(usage: Usage) -> ChoicePrompt:
	# 赤は実際に払った色で判定する（白で赤を払った場合も含む。返却するのは元の白のまま）。
	var reds: Array[Mana] = []
	for i in usage.paid.size():
		if usage.paid_colors[i] == ManaColor.RED:
			reds.append(usage.paid[i])
	if reds.is_empty():
		return null
	return ChoicePrompt.new(ChoicePromptKind.RETURN_PAID_RED, reds)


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
