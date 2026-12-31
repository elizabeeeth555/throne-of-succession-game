class_name LogText
extends RefCounted
## 戦闘ログの記録（BattleLogEntry）を画面に出す文にする。記録の中身は進め役が決め、ここでは整形だけを行う。


## 記録1件を文にする。side_name は陣営（Side）の表示名を返す Callable。
## 返す辞書は text（文）と is_heading（ターンの区切り〈見出し〉か）。
static func format(entry: BattleLogEntry, side_name: Callable) -> Dictionary:
	if entry is TurnStartedEntry:
		var e := entry as TurnStartedEntry
		var carried: String = "　持越：%s" % GameText.mana_list(e.carried) if not e.carried.is_empty() else ""
		return _line("ターン%d　%sの手番　引いた：%s%s" % [e.turn, side_name.call(e.side), GameText.mana_list(e.drawn), carried], true)
	if entry is PlayedEntry:
		var e := entry as PlayedEntry
		return _line("%s：%s（支払い：%s）%s" % [side_name.call(e.side), PlayableText.name_of(e.used), _paid(e), _damage(e.body_damage)], false)
	if entry is ManaEventEntry:
		return _line(_mana_event((entry as ManaEventEntry).event, side_name), false)
	if entry is TraitTriggeredEntry:
		var e := entry as TraitTriggeredEntry
		return _line("%sの「%s」が発動" % [side_name.call(e.side), TraitText.name_of(e.trait_instance)], false)
	if entry is InscriptionTriggeredEntry:
		var e := entry as InscriptionTriggeredEntry
		var described: String = InscriptionText.describe(e.inscription.source) if e.inscription.source is Inscription else "刻印"
		return _line("%sの刻印「%s」が発動" % [side_name.call(e.side), described], false)
	if entry is VitalsChangedEntry:
		var e := entry as VitalsChangedEntry
		return _line("%s　%s" % [side_name.call(e.side), _vitals(e)], false)
	if entry is PendingEffectAddedEntry:
		var e := entry as PendingEffectAddedEntry
		return _line("%sに待機効果「%s」（%s）" % [side_name.call(e.owner_side), PendingEffectText.describe(e.effect), GameText.expiry(e.effect.expiry())], false)
	if entry is PendingEffectRemovedEntry:
		var e := entry as PendingEffectRemovedEntry
		return _line("%sの待機効果「%s」が消えた" % [side_name.call(e.owner_side), PendingEffectText.describe(e.effect)], false)
	if entry is ManaSavedEntry:
		var e := entry as ManaSavedEntry
		return _line("%sが自ターンを終えた（保存：%s）" % [side_name.call(e.side), GameText.mana_list(e.saved)], false)
	if entry is BattleEndedEntry:
		var e := entry as BattleEndedEntry
		return _line("決着：%sの勝利" % side_name.call(e.winner), true)
	return _line(str(entry), false)


# 支払ったマナ。白は、実際に払った色を添える（「白→赤」）。
static func _paid(e: PlayedEntry) -> String:
	if e.paid.is_empty():
		return "なし"
	var names := PackedStringArray()
	for i in e.paid.size():
		var kind := ManaKind.of(e.paid[i])
		if i < e.paid_colors.size():
			kind = kind.paying_as(e.paid_colors[i])
		names.append(GameText.mana_kind(kind))
	return "・".join(names)


static func _mana_event(event: ManaEvent, side_name: Callable) -> String:
	var side: String = side_name.call(event.side)
	match event.kind:
		ManaEvent.Kind.BOMB_PLACED:
			return "%sの袋の「%s」が爆弾になった" % [side, GameText.token(BagToken.base(event.from_token))]
		ManaEvent.Kind.BOMB_EXPLODED:
			return "%sが爆弾を引いて爆発（抽選枠を1つ消費）　%d → %s" % [side, event.amount, _damage_text(event.damage)]
		ManaEvent.Kind.WHITENED:
			return "%sの袋の「%s」が白になった%s" % [side, GameText.token(BagToken.base(event.from_token)), "（この戦闘の補充にも維持）" if event.persists else ""]
		ManaEvent.Kind.REORGANIZED:
			return "%sの袋の「%s」が「%s」に変わった（補充用構成も更新）" % [side, GameText.token(event.from_token), GameText.token(event.to_token)]
		ManaEvent.Kind.TUNED:
			return "%sのマナが %s から %s に変わった" % [side, GameText.color(event.from_color), GameText.color(event.to_color)]
		ManaEvent.Kind.ENHANCED_ATTACK:
			return "%sの攻撃強化マナが発動　%d → %s" % [side, event.amount, _damage_text(event.damage)]
		ManaEvent.Kind.ENHANCED_BARRIER:
			return "%sの防御強化マナが発動　バリア+%d" % [side, event.amount]
		ManaEvent.Kind.BAG_DESTROYED:
			return "%sの袋の「%s」が破壊された（補充用構成からも除かれた）" % [side, GameText.token(BagToken.base(event.from_token))]
	return "特殊マナの出来事"


static func _damage_text(result: DamageResult) -> String:
	var detail := PackedStringArray()
	if result.barrier_damage > 0:
		detail.append("バリアで%d吸収" % result.barrier_damage)
	detail.append("HPに%d" % result.hp_damage)
	return "・".join(detail)


static func _line(text: String, is_heading: bool) -> Dictionary:
	return {"text": text, "is_heading": is_heading}


static func _damage(results: Array[DamageResult]) -> String:
	if results.is_empty():
		return ""
	var parts := PackedStringArray()
	for result in results:
		var detail := PackedStringArray()
		if result.barrier_damage > 0:
			detail.append("バリアで%d吸収" % result.barrier_damage)
		detail.append("HPに%d" % result.hp_damage)
		if result.nullified > 0:
			detail.append("%d無効" % result.nullified)
		parts.append("・".join(detail))
	return "　→ %s" % "／".join(parts)


static func _vitals(e: VitalsChangedEntry) -> String:
	var parts := PackedStringArray()
	if e.hp_before != e.hp_after:
		parts.append("HP %d→%d" % [e.hp_before, e.hp_after])
	if e.barrier_before != e.barrier_after:
		parts.append("バリア %d→%d" % [e.barrier_before, e.barrier_after])
	return "、".join(parts)
