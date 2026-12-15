class_name PaymentOptions
extends RefCounted
## 使えるものの合法な支払い方の一覧。画面と敵の行動の選び方が同じ一覧を使う。合法性の判定は Battle.can_play に任せる。


## 手番の陣営がこれを使うときの合法な支払い方。同じ種類（色・持ち越し）の並びになる支払いは1つにまとめる（個体の違いは区別しない）。
## 決着後、または使えるものにないときは空。
static func options_for(battle: Battle, playable: Variant) -> Array[PaymentOption]:
	var options: Array[PaymentOption] = []
	if battle.is_over():
		return options
	var found: Playable = battle.active.find_playable(playable)
	if found == null:
		return options

	var available: Array[Mana] = battle.active.available_mana
	var cost: Array[int] = found.cost
	var assignments: Array = []
	_collect_assignments(available, cost, [], [], {}, assignments, PlayLegality.wildcard_budget(battle.active) > 0)
	var seen: Dictionary = {}
	for entry: Dictionary in assignments:
		var assignment: Array = entry["mana"]
		var colors: Array[int] = []
		colors.assign(entry["colors"])
		var key: String = _equivalence_key(cost, assignment, colors)
		if seen.has(key):
			continue
		seen[key] = true

		# 使用済み・同名の待機効果・効果ごとの判定は、合法性の判定1か所に任せる（必要な選択は、支払いの後に選ぶので、まだなくてよい）。
		# 合法でない並びは記録済みの鍵に残るが、同じ鍵の並びは種類が同じなので、合法性も同じになる。
		# 個体ごとの性質（面・強化・払う色）は ManaKind が持つので、同じ種類の並びは1つにまとまる。
		var payment: Array[int] = []
		var kinds: Array[ManaKind] = []
		for i in assignment.size():
			var mana: Mana = assignment[i]
			payment.append(mana.id)
			kinds.append(ManaKind.of(mana).paying_as(colors[i]))
		if battle.can_play_before_choosing(PlayRequest.new(playable, payment, null, [] as Array[int], {}, colors)):
			options.append(PaymentOption.new(kinds, payment, colors))
	return options


# 各枠に、色の合う未使用の個体（白は払う色ごとに別の割り当て）を割り当てる組み合わせを、使えるマナの並び順の深さ優先で集める。
# 1件は {mana: 枠ごとの個体, colors: 枠ごとに払う色}。最終的な判定は合法性の判定で行う。
# wildcard なら、白以外の実マナも別の色で払う並びを集める（何個まで許すかは合法性の判定で絞る）。
static func _collect_assignments(available: Array[Mana], cost: Array[int], current: Array, colors: Array, taken: Dictionary, out: Array, wildcard: bool = false) -> void:
	var slot: int = current.size()
	if slot == cost.size():
		out.append({"mana": current.duplicate(), "colors": colors.duplicate()})
		return
	for i in available.size():
		if taken.has(i):
			continue
		for paid_color in PlayLegality.payable_colors(cost[slot], available[i], wildcard):
			taken[i] = true
			current.append(available[i])
			colors.append(paid_color)
			_collect_assignments(available, cost, current, colors, taken, out, wildcard)
			colors.pop_back()
			current.pop_back()
			taken.erase(i)


# 並びの同値を表す鍵：同じ種類の枠どうしを入れ替えても同じ支払いとみなす（枠の種類ごとに、払うマナの種類を並べ替えて連ねる）。
static func _equivalence_key(cost: Array[int], assignment: Array, colors: Array[int]) -> String:
	var groups: Dictionary = {}
	for i in cost.size():
		if not groups.has(cost[i]):
			groups[cost[i]] = []
		groups[cost[i]].append(ManaKind.of(assignment[i]).paying_as(colors[i]))
	var slots: Array = groups.keys()
	slots.sort()
	var parts: PackedStringArray = []
	for slot: int in slots:
		var kinds: Array = groups[slot]
		kinds.sort_custom(func(a: ManaKind, b: ManaKind) -> bool: return a.compare_to(b) < 0)
		var texts: PackedStringArray = []
		for kind: ManaKind in kinds:
			texts.append("%d/%s/%d/%d" % [kind.color, kind.is_carried, kind.enhancement, kind.paid_as])
		parts.append("%d:%s" % [slot, ",".join(texts)])
	return "|".join(parts)
