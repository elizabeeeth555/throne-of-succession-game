class_name PlayLegality
extends RefCounted
## カード・固有行動の使用の合法性の判定。状態も乱数も変えない。英雄と敵で同じ判定を使う。
## どれにも共通の判定（同名の待機効果を含む）と、効果ごとの判定（CardEffect.find_error）の2層にする。


## 手番の陣営がこの要求で使えるかを判定し、使えるなら使用の内容を返す。
## require_choices が false なら、必要な選択がまだ出ていなくてもよい（出ている選択が不正なら使えない）。
## 支払い方の列挙・使えるかの表示に使い、使うとき（Battle.play）は true にする。
static func validate(battle: Battle, request: PlayRequest, require_choices: bool = true) -> PlayCheck:
	var prepared: PlayCheck = prepare(battle, request)
	if not prepared.is_ok():
		return prepared
	var error: String = prepared.usage.used.effect.find_error(prepared.usage)
	if error == "":
		error = _find_choice_error(prepared.usage, require_choices)
	if error != "":
		return PlayCheck.new(null, error)
	return prepared


## この使用に求める選択（カード本体の選択、続いて待機効果の選択）。選択が要らなければ空。
static func choice_prompts(usage: Usage) -> Array[ChoicePrompt]:
	var prompts: Array[ChoicePrompt] = []
	var body: ChoicePrompt = usage.used.effect.choice_prompt(usage)
	if body != null:
		prompts.append(body)
	for effect in usage.user.pending_effects:
		var prompt: ChoicePrompt = effect.choice_prompt(usage)
		if prompt != null:
			prompt.pending_key = effect.key()
			prompts.append(prompt)
	return prompts


# 求める選択が出ているか・選択肢にあるか、求めていない選択が付いていないか。
static func _find_choice_error(usage: Usage, require_choices: bool) -> String:
	var body: ChoicePrompt = usage.used.effect.choice_prompt(usage)
	if body != null:
		if usage.choice == null:
			if require_choices:
				return "選択が必要です。"
		elif not body.accepts(usage.choice):
			return "選択が選択肢にありません。"

	var expected: Dictionary = {}
	for effect in usage.user.pending_effects:
		var prompt: ChoicePrompt = effect.choice_prompt(usage)
		if prompt == null:
			continue
		expected[effect.key()] = true
		if not usage.pending_choices.has(effect.key()):
			if require_choices:
				return "待機効果 %s の選択が必要です。" % effect.key()
		elif not prompt.accepts(usage.pending_choices[effect.key()]):
			return "待機効果 %s の選択が選択肢にありません。" % effect.key()
	for key in usage.pending_choices:
		if not expected.has(key):
			return "待機効果 %s は選択を求めていません。" % str(key)
	return ""


## 共通の判定だけを行い、使用の内容を組み立てる。候補を出す効果なら候補も作る（戦闘の乱数は進めない）。
## 固有の判定（選択の検証を含む）はしないので、選択を決める前の候補の提示に使う。
static func prepare(battle: Battle, request: PlayRequest) -> PlayCheck:
	var common: Dictionary = _validate_common(battle, request)
	if common.has("error"):
		return PlayCheck.new(null, common["error"])
	var used: Playable = common["used"]
	var paid: Array[Mana] = common["paid"]
	var paid_colors: Array[int] = common["paid_colors"]

	var attach: Dictionary = _check_same_name_pending_effect(battle.active, used)
	if attach.has("error"):
		return PlayCheck.new(null, attach["error"])

	var usage := Usage.new(battle, battle.active_side, used, paid, request.choice)
	usage.paid_colors = paid_colors
	usage.can_attach_pending_effect = attach["can_attach"]
	usage.extra_paid_count = request.extra_payment.size()
	usage.pending_choices = request.pending_choices
	usage.substituted_slots = common["substituted"]
	usage.substitute_kind = common["substitute_kind"] if usage.substituted_slots > 0 else SubstitutePayment.NONE
	usage.counted_colors = common["counted_colors"]
	if used.effect.is_candidate_effect():
		if not battle.can_peek_candidates():
			return PlayCheck.new(null, "候補を出すカードには、状態を取り出せる乱数（DeterministicRandom）が必要です。")
		usage = usage.with_candidates(battle.peek_candidates(used.effect, usage))
	return PlayCheck.new(usage, "")


# どれにも共通の判定：決着・使えるものにあるか・使用制限・枠の数・重複・存在・色。
# 使えるなら {used, paid}、使えないなら {error} を返す。
static func _validate_common(battle: Battle, request: PlayRequest) -> Dictionary:
	if battle.is_over():
		return {"error": "戦闘は決着しています。"}

	var active: Combatant = battle.active
	var found: Playable = active.find_playable(request.playable)
	if found == null:
		return {"error": "%s は使えるもの（手札・固有行動）にありません。" % str(request.playable)}

	# 固有行動はマナが許す限り反復できるので、使用済みかを見るのは自ターン1回のもの（カード）だけ。
	if found.usage_limit == UsageLimit.ONCE_PER_TURN and active.is_used(found.key):
		return {"error": "このカードはこの自ターンに使用済みです。"}

	var cost: Array[int] = found.current_cost(active)
	var payment: Array[int] = request.payment
	if payment.size() != cost.size():
		return {"error": "コスト%d枠に対して%d個のマナが指定されています。" % [cost.size(), payment.size()]}

	# 1個の実マナで複数の枠を満たすことはできない（代償で払う枠の印は数えない）。
	var distinct: Dictionary = {}
	var substituted: int = 0
	for id in payment:
		if SubstitutePayment.of_payment_id(id) == SubstitutePayment.NONE:
			distinct[id] = true
		else:
			substituted += 1
	if distinct.size() + substituted != payment.size():
		return {"error": "同じマナを複数の枠に使えません。"}
	var substitute_error: String = _find_substitute_error(found, active, payment, substituted)
	if substitute_error != "":
		return {"error": substitute_error}

	var requested: Array[int] = request.payment_colors
	if not requested.is_empty() and requested.size() != cost.size():
		return {"error": "コスト%d枠に対して%d個の払う色が指定されています。" % [cost.size(), requested.size()]}

	var paid: Array[Mana] = []
	var paid_colors: Array[int] = []
	var wildcards: int = wildcard_budget(active)
	var recolored: int = 0
	var counted: Array[int] = []
	for i in cost.size():
		if SubstitutePayment.of_payment_id(payment[i]) != SubstitutePayment.NONE:
			# 代償で払った枠：固定色の枠はその色を数え、任意の枠は色がないので数えない。
			if cost[i] != CostSlot.ANY:
				counted.append(slot_color(cost[i]))
			continue
		var slot_mana: Mana = _find_available(active, payment[i])
		if slot_mana == null:
			return {"error": "使えるマナにID %d がありません。" % payment[i]}
		var paid_color: int = _resolve_paid_color(cost[i], slot_mana, requested[i] if not requested.is_empty() else -1, wildcards > 0)
		if paid_color < 0:
			return {"error": "コストの%d枠目（%d）を%sのマナでは満たせません（払う色が合わないか、白の払う色が未指定です）。" % [i + 1, cost[i], ManaColor.to_name(slot_mana.color)]}
		# 白以外の実マナを元の色と違う色で払えるのは、彩換が許す個数まで。
		if not slot_mana.is_white() and paid_color != slot_mana.color:
			recolored += 1
		paid.append(slot_mana)
		paid_colors.append(paid_color)
		# 色数条件：白マナ払いは数えない。固定色の枠はその色を常に数え、任意の枠は払った色を数える。
		if not slot_mana.is_white():
			counted.append(slot_color(cost[i]) if cost[i] != CostSlot.ANY else paid_color)
	if recolored > wildcards:
		return {"error": "元の色と違う色で払えるのは%d個までです。" % wildcards}

	# 追加の支払い：追加を認めるカードだけ。どの色の実マナでもよく、印字の枠と同じマナは使えない。
	if not request.extra_payment.is_empty():
		if not found.effect.allows_extra_payment():
			return {"error": "このカードは追加で支払えません。"}
		for id in request.extra_payment:
			if distinct.has(id):
				return {"error": "同じマナを複数の枠に使えません。"}
			distinct[id] = true
			var extra_mana: Mana = _find_available(active, id)
			if extra_mana == null:
				return {"error": "使えるマナにID %d がありません。" % id}
			paid.append(extra_mana)
			paid_colors.append(extra_mana.color)
			if not extra_mana.is_white():
				counted.append(extra_mana.color)
	return {"used": found, "paid": paid, "paid_colors": paid_colors, "substituted": substituted, "substitute_kind": found.effect.substitute_payment(), "counted_colors": counted}


# 代償で払う枠（バリア・ライフ）の判定：カードの効果が認める方式だけ、足りる量まで。ライフは払った後にHPが残ること。
# 使えるなら空文字、使えないなら理由。
static func _find_substitute_error(used: Playable, user: Combatant, payment: Array[int], substituted: int) -> String:
	if substituted == 0:
		return ""
	var allowed: int = used.effect.substitute_payment()
	if allowed == SubstitutePayment.NONE:
		return "このカードはマナの代わりに代償で払えません。"
	for id in payment:
		var kind: int = SubstitutePayment.of_payment_id(id)
		if kind != SubstitutePayment.NONE and kind != allowed:
			return "このカードの代償は%sです。" % SubstitutePayment.to_name(allowed)
	var total: int = substituted * SubstitutePayment.AMOUNT
	if allowed == SubstitutePayment.BARRIER and user.barrier < total:
		return "バリアが%d必要です。" % total
	if allowed == SubstitutePayment.LIFE and user.hp <= total:
		return "ライフが%dを超えて必要です。" % total
	return ""


static func _find_available(combatant: Combatant, id: int) -> Mana:
	for mana in combatant.available_mana:
		if mana.id == id:
			return mana
	return null


# 同名の待機効果。使う陣営に、効果が宣言したキーの待機効果が残っている間は、待機効果だけのカードは使えない（合法な手に含めない）。
# 即時効果も持つカードは使え、待機効果は付けない（追加・上書き・期限延長をしない）。
# 2段目の待機効果は別のキーなので、ここでは数えない。
# {can_attach} か {error} を返す。
static func _check_same_name_pending_effect(user: Combatant, used: Playable) -> Dictionary:
	var effect: CardEffect = used.effect
	if not effect.declares_pending_effect() or not user.has_pending_effect(effect.pending_effect_key()):
		return {"can_attach": true}
	if not effect.has_immediate_effect():
		return {"error": "同名の待機効果（%s）が残っている間は使えません。" % effect.pending_effect_key()}
	return {"can_attach": false}


## 手番の陣営が次の使用の支払いで、実マナを任意の色として払える個数（待機効果 PendingEffect.payment_wildcards の合計。彩換）。
static func wildcard_budget(combatant: Combatant) -> int:
	var total: int = 0
	for effect in combatant.pending_effects:
		total += effect.payment_wildcards()
	return total


## このマナ1個で印字コストの1枠を払うときの、払う色の選択肢（赤・青・黄）。
## 白以外は自分の色（枠に合わなければ空）、白は枠の色（任意枠なら赤・青・黄のどれでも）。
## wildcard（彩換が許す）なら、白以外も白と同じく枠の色（任意枠なら赤・青・黄のどれでも）で払える
## （どの実マナを何個任意色にするかの上限は、使用の合法性の判定で見る）。
static func payable_colors(slot: int, mana: Mana, wildcard: bool = false) -> Array[int]:
	var result: Array[int] = []
	if mana.color != ManaColor.WHITE and not wildcard:
		if satisfies(slot, mana.color):
			result.append(mana.color)
		return result
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		if satisfies(slot, color):
			result.append(color)
	return result


# 払う色を決める。requested は指定された色（なければ -1）。決まらない・枠に合わないなら -1。
# 白以外は自分の色で払い、白は枠の色（任意枠は指定が要る）で払う。色の指定がなければ、彩換があっても元の色（白は枠の色）で払う。
static func _resolve_paid_color(slot: int, mana: Mana, requested: int, wildcard: bool = false) -> int:
	if requested >= 0:
		return requested if payable_colors(slot, mana, wildcard).has(requested) else -1
	var options: Array[int] = payable_colors(slot, mana)
	return options[0] if options.size() == 1 else -1


## 色枠（赤・青・黄）の色。任意枠は色を持たないのでエラーにして赤。
static func slot_color(slot: int) -> int:
	match slot:
		CostSlot.RED:
			return ManaColor.RED
		CostSlot.BLUE:
			return ManaColor.BLUE
		CostSlot.YELLOW:
			return ManaColor.YELLOW
	push_error("色の枠ではありません：%d" % slot)
	return ManaColor.RED


## この色の実マナ1個で、印字コストの1枠を満たせるか。
static func satisfies(slot: int, color: int) -> bool:
	match slot:
		CostSlot.ANY:
			return true
		CostSlot.RED:
			return color == ManaColor.RED
		CostSlot.BLUE:
			return color == ManaColor.BLUE
		CostSlot.YELLOW:
			return color == ManaColor.YELLOW
	push_error("コストの枠が範囲外です：%d" % slot)
	return false
