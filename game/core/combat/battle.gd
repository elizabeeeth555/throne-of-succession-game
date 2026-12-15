class_name Battle
extends RefCounted
## 戦闘の共通土台（1対1・交互ターン・マナ袋・支払い・マナプール・解決順の段・勝敗判定・候補の提示と確定・ターン内の履歴・待機効果の期限とフックの呼び出し）。
## 具体的なカード・敵は持たず、呼び出し側から渡されたものを解決する。ダメージの計算と適用は DamageResolver が行う。
## 英雄・敵どちらの操作も、手番の陣営に対する同じ操作として呼び出す。手札のカードも固有行動も同じ操作（play）で使う。
## 抽選数・プール上限・使えるものは陣営ごとの値（CombatantSetup）に従う。
##
## 乱数は外から渡し、テストで引く順番を固定できるようにする。消費する順番は次のとおりに固定する。
## ・戦闘開始時の順列の確定：順列を公開する袋（敵）の構成のシャッフル（予約袋の生成も同じ乱数。現袋が次回の通常抽選に足りなくなった時点）
## ・自ターン開始の抽選：手番が移った陣営の袋から、その陣営の抽選数ぶん1個ずつ
## ・カード・固有行動の使用：候補（支払いの確定の直前）→本体の解決の段で、効果の中の抽選などを解決の順に
##   （支払いは乱数を消費しないので、候補を支払いの前に作っても消費の順番は変わらない）
## 合法性の判定・候補の提示では進めない（候補は状態を写した別の乱数で作る）。

## 解決の段に入る直前に通知する（段の順番と、決着後に進まないことを外から確かめるため）。
signal stage_starting(stage: int)
## ダメージ1件を適用し、勝敗を判定して決着しなかったときに、文脈・結果・受けた陣営を通知する。
## 待機効果はこの後に PendingEffect.on_damage_taken で受け取る。
signal damage_taken(context: DamageContext, result: DamageResult, target: int)

var hero: Combatant
var enemy: Combatant
## 手番の陣営。
var active_side: int = Side.HERO
## 勝者（Side）。決着していなければ null。
var winner: Variant = null

## 手番の陣営。
var active: Combatant:
	get:
		return get_combatant(active_side)

## 手番でない陣営。
var opponent: Combatant:
	get:
		return get_combatant(Side.other(active_side))

var _random: RandomSource
var _next_mana_id: int = 1

# カード・固有行動の使用の通し番号と、その使用を解決中か。待機効果を付けた使用を覚えておき、その使用自身には反応させない
# （「次のカード」は付けたカードを含まない）。
var _play_serial: int = 0
var _is_resolving_play: bool = false

# 手番の陣営の自ターンが始まった時点の使用の通し番号。これ以下の番号で付いた待機効果は、今の自ターンより前（または自ターン開始の時点）に付いたもの
# （期限が「持ち主の次の自ターン終了」の待機効果を、付けた自ターンの終了では失効させないために使う）。
# 途中の状態から組み立てた戦闘では0で、最初から付いている待機効果は今の自ターンより前に付いたものとして扱う。
var _turn_start_play_serial: int = 0


## 戦闘を開始し、先手の英雄の自ターンを始める（マナを引く）。条件が不正なら push_error して null を返す。
static func start(hero_setup: CombatantSetup, enemy_setup: CombatantSetup, random: RandomSource) -> Battle:
	if random == null:
		push_error("乱数が指定されていません。")
		return null
	var battle := Battle.new()
	battle._random = random
	# 順列を公開する袋（敵）の順列は、英雄の最初の抽選より前に確定させる。
	battle.hero = Combatant.create(hero_setup, random)
	battle.enemy = Combatant.create(enemy_setup, random)
	if battle.hero == null or battle.enemy == null:
		return null
	battle.active_side = Side.HERO
	battle._start_traits(Side.HERO)
	battle._start_traits(Side.ENEMY)
	battle._start_turn(Side.HERO)
	return battle


## 途中の状態から戦闘を組み立てる（手番の陣営の自ターンの途中から始める）。自ターン開始の処理はしない。
## ターンの途中としてありえない状態（手番でない陣営に使えるマナがある、手番の陣営にプールがある、マナIDが重複しているなど）なら
## push_error して null を返す。
static func from_state(p_hero: Combatant, p_enemy: Combatant, p_active_side: int, random: RandomSource) -> Battle:
	if p_hero == null or p_enemy == null or random == null:
		push_error("陣営または乱数が指定されていません。")
		return null
	if not Side.is_defined(p_active_side):
		push_error("手番の陣営が範囲外です：%d" % p_active_side)
		return null
	var battle := Battle.new()
	battle.hero = p_hero
	battle.enemy = p_enemy
	battle._random = random
	battle.active_side = p_active_side

	# 使えるマナは自ターン中だけ、プールは自ターン開始で使えるマナに移るので、それぞれ片方の陣営にしかない。
	var active_combatant: Combatant = battle.active
	var opponent_combatant: Combatant = battle.opponent
	if not opponent_combatant.available_mana.is_empty():
		push_error("手番でない陣営は使えるマナを持てません。")
		return null
	if not active_combatant.pool.is_empty():
		push_error("手番の陣営はプールを持てません。")
		return null

	var drawn_count: int = 0
	var carried_count: int = 0
	for mana in active_combatant.available_mana:
		if mana.is_carried:
			carried_count += 1
		else:
			drawn_count += 1
	if drawn_count > active_combatant.draw_count or carried_count > active_combatant.max_pool_size or opponent_combatant.pool.size() > opponent_combatant.max_pool_size:
		push_error("使えるマナまたはプールの個数が上限を超えています。")
		return null

	var ids: Dictionary = {}
	var count: int = 0
	var max_id: int = 0
	for combatant in [p_hero, p_enemy]:
		for mana in combatant.available_mana + combatant.pool:
			ids[mana.id] = true
			count += 1
			max_id = maxi(max_id, mana.id)
	if ids.size() != count:
		push_error("マナIDが重複しています。")
		return null
	battle._next_mana_id = 1 if count == 0 else max_id + 1
	return battle


## 今の状態をそのまま写した別の戦闘を作る。敵の行動の選び方が、共通の状態遷移で仮に使ってみるために使う。
## 写した後は、どちらを操作してももう一方は変わらない。この戦闘の乱数は写さず、渡された乱数を使う
## （写した戦闘で引くマナ・候補は本当の次回の抽選結果とは別物になり、仮の実行で非公開の未来を覗けない）。
## 通知の受け手（シグナル）は写さない。
func fork(random: RandomSource) -> Battle:
	if random == null:
		push_error("乱数が指定されていません。")
		return null
	var copy := Battle.new()
	copy.hero = hero.copy()
	copy.enemy = enemy.copy()
	copy.active_side = active_side
	copy.winner = winner
	copy._random = random
	copy._next_mana_id = _next_mana_id
	copy._play_serial = _play_serial
	copy._turn_start_play_serial = _turn_start_play_serial
	return copy


func is_over() -> bool:
	return winner != null


func get_combatant(side: int) -> Combatant:
	return hero if side == Side.HERO else enemy


## 手番の陣営がこの要求でカード・固有行動を使えるか。判定だけで、状態も乱数も変えない。
func can_play(request: PlayRequest) -> bool:
	return PlayLegality.validate(self, request).is_ok()


## 必要な選択がまだ出ていなくても、選択が済めば使えるか。支払い方の列挙・使えるカードの表示に使う。判定だけで、状態も乱数も変えない。
## 出ている選択が不正なら false。
func can_play_before_choosing(request: PlayRequest) -> bool:
	return PlayLegality.validate(self, request, false).is_ok()


## この要求（使うもの・支払い・追加の支払い）で、使う前に選ばせる選択。選択が要らない、または要求が選択以外の理由で使えないなら空。
## 画面はこの選択を出し終えてから、選択を付けた要求を play に渡す。判定だけで、状態も乱数も変えない。
func choice_prompts(request: PlayRequest) -> Array[ChoicePrompt]:
	var check: PlayCheck = PlayLegality.validate(self, request, false)
	if not check.is_ok():
		return []
	return PlayLegality.choice_prompts(check.usage)


## 候補を出すカードの候補を提示する。状態も乱数も変えないので、何度呼んでも同じ候補になる。
## 選択はこの候補から選んで play に渡す。確定のときに同じ候補を作り直して解決する。
## request は使うものと支払い。選択は付けない（選択の検証を含む固有の判定は can_play で行う）。
## 要求に選択が付いている・決着後・使用済み・支払いが不正など共通の判定で使えない・候補を出さないカード・
## 乱数が DeterministicRandom でない場合は、push_error して空の配列を返す。
func preview_candidates(request: PlayRequest) -> Array:
	if request.choice != null:
		push_error("候補の提示の要求には選択を付けません。")
		return []
	var check: PlayCheck = PlayLegality.prepare(self, request)
	if not check.is_ok():
		push_error(check.error)
		return []
	if not check.usage.used.effect.is_candidate_effect():
		push_error("このカードは候補を提示しません。")
		return []
	return check.usage.candidates


## 手番の陣営がカード・固有行動を使う。支払い・対象・選択がすべて合法と確定してから状態を変えるので、不正な要求では何も変わらない。
## 決着後、使用済みのカード、支払いや選択が不正など、使えない場合は、error に理由が入った結果を返す。
func play(request: PlayRequest) -> PlayOutcome:
	var check: PlayCheck = PlayLegality.validate(self, request)
	if not check.is_ok():
		return PlayOutcome.new([], check.error)
	var usage: Usage = check.usage
	var confirm_error: String = _confirm_candidates(usage)
	if confirm_error != "":
		return PlayOutcome.new([], confirm_error)

	_play_serial += 1
	_is_resolving_play = true
	_resolve_stages(usage)
	_is_resolving_play = false
	return PlayOutcome.new(usage.paid, "")


## 手番の陣営の自ターンを終える。保存しなかったマナと使わなかった持ち越しマナは消滅し、相手の自ターンが始まる。
## pool_mana_ids はマナプールへ保存する、未使用の当ターン抽選分のID（0〜手番の陣営のプール上限個）。
## 決着後、または保存の指定が不正な場合は、何も変えずに理由を返す。終えられたら空文字。
func end_turn(pool_mana_ids: Array[int]) -> String:
	var check: Dictionary = validate_end_turn(pool_mana_ids)
	if check.has("error"):
		return check["error"]
	var saved: Array[Mana] = check["saved"]

	# 期限が自ターンの終了の待機効果：終了のフックを受けてから失効する。決着したらターンは移らない。
	var ending: Array[PendingEffect] = []
	for effect in active.pending_effects:
		if effect.expiry() == PendingEffectExpiry.OWNER_TURN_END:
			ending.append(effect)
	for effect in ending:
		_run_hook(active_side, effect, func(hook_context: PendingEffectContext) -> void:
			effect.on_owner_turn_ending(hook_context))
	_remove_pending_effects(active_side, ending)
	if is_over():
		return ""

	active.end_turn(saved)
	# 手番の陣営の待機効果のうち、次の自ターンの終了が期限で、今の自ターンより前に付いたもの（今終えた自ターンが「次の自ターン」）を失効させる。
	var owner_combatant: Combatant = active
	owner_combatant.remove_pending_effects(func(e: PendingEffect) -> bool:
		return e.expiry() == PendingEffectExpiry.OWNER_NEXT_TURN_END and owner_combatant.added_in_play_of(e) <= _turn_start_play_serial)
	# 相手の待機効果のうち、直後の相手ターン（今終えた自ターン）の終了が期限のものを失効させる。
	opponent.remove_pending_effects(func(e: PendingEffect) -> bool:
		return e.expiry() == PendingEffectExpiry.NEXT_OPPONENT_TURN_END)
	active_side = Side.other(active_side)
	_start_turn(active_side)
	return ""


## 手番の陣営がこの保存の指定で自ターンを終えられるかを判定し、終えられるなら保存するマナを返す。判定だけで、状態も乱数も変えない。
## 終えられるなら {saved: Array[Mana]（指定の順）}、終えられないなら {error: 理由}。
func validate_end_turn(pool_mana_ids: Array[int]) -> Dictionary:
	if is_over():
		return {"error": "戦闘は決着しています。"}
	var active_combatant: Combatant = active
	if pool_mana_ids.size() > active_combatant.max_pool_size:
		return {"error": "マナプールに保存できるのは%d個までです。" % active_combatant.max_pool_size}
	var distinct: Dictionary = {}
	for id in pool_mana_ids:
		distinct[id] = true
	if distinct.size() != pool_mana_ids.size():
		return {"error": "同じマナを重複して保存できません。"}

	var saved: Array[Mana] = []
	for id in pool_mana_ids:
		var found: Mana = null
		for mana in active_combatant.available_mana:
			if mana.id == id:
				found = mana
				break
		if found == null:
			return {"error": "使えるマナにID %d がありません。" % id}
		if found.is_carried:
			return {"error": "持ち越したマナは再保存できません。"}
		saved.append(found)
	return {"saved": saved}


## ダメージ1件を計算して適用し、両陣営のHPで勝敗を判定する。決着しなければ受けたダメージを通知する（damage_taken）。
## どの発生源のダメージも、ここを通して適用する。
## body はダメージを出したカード・固有行動の本体の使用（本体によらないダメージでは null）。
## 決着後に呼んだ場合は、エラーにして何も適用しない（すべて0を返す）。
func apply_damage(target: int, amount: int, context: DamageContext, body: Usage = null) -> DamageResult:
	if is_over():
		push_error("戦闘は決着しています。")
		return DamageResult.new()

	# 与える側の待機効果の修正は倍率・加算の段に入り、消費するものは適用した直後に取り除く。
	var modification: Dictionary = _collect_modifications(context.source, OutgoingValue.new(OutgoingValueKind.DAMAGE, amount, body, context))
	var result: DamageResult = DamageResolver.apply(get_combatant(target), amount, context, modification["total"], _is_nullified(target, context, body))
	_remove_pending_effects(context.source, modification["consumed"])
	winner = decide_winner(hero.hp, enemy.hp)

	# 履歴には決着した場合も記録する。通知より先に記録する。
	# 記録するのは本体の直接ダメージだけ。
	if body != null and context.is_direct():
		get_combatant(context.source).turn_record.add_body_damage(result)

	# 勝敗が確定したら以降の処理をしない（解決順の段）ので、反応する効果には決着しなかったダメージだけを通知する。
	# 判定の前に反応させると、とどめのダメージへの反撃で相打ちになり、勝者が変わってしまう。
	# 反応がダメージを出す場合も、このメソッドを通して改めて判定される。
	if not is_over():
		damage_taken.emit(context, result, target)
		_notify_damage_taken(target, context, result)
	return result


## 受ける陣営の待機効果が、このダメージを完全に無効にするか（自分自身へのダメージは対象外）。
func _is_nullified(target: int, context: DamageContext, body: Usage) -> bool:
	if context.source == target:
		return false
	for effect in _reacting_pending_effects(get_combatant(target)):
		if effect.nullifies_damage(context, body):
			return true
	return false


## 陣営がバリアを得る。得た量はターン内の履歴の合計にも足す。body はバリアを出したカード・固有行動の本体の使用（本体によらないバリアでは null）。
func gain_barrier(side: int, amount: int, body: Usage) -> void:
	var modification: Dictionary = _collect_modifications(side, OutgoingValue.new(OutgoingValueKind.BARRIER, amount, body, null))
	var total: OutgoingTotal = modification["total"]
	var gained: int = total.apply(amount)
	var combatant: Combatant = get_combatant(side)
	combatant.gain_barrier(gained)
	combatant.turn_record.add_barrier_gained(gained)
	_remove_pending_effects(side, modification["consumed"])


## 手番の陣営が袋から1個追加で引き、当ターン抽選分として使えるマナに加える。手番でない陣営を指定した場合は、エラーにして何もしない。
func draw_mana(side: int) -> void:
	if side != active_side:
		push_error("追加で引けるのは手番の陣営だけです。")
		return
	active.add_drawn_mana(_draw_one(active))


## 待機効果を付ける。同じキーの待機効果が付いていれば付けずに false を返す。
func try_add_pending_effect(owner_side: int, effect: PendingEffect) -> bool:
	return get_combatant(owner_side).try_add_pending_effect(effect, _play_serial)


## この待機効果（同じ参照）を取り除く。
func remove_pending_effect(owner_side: int, effect: PendingEffect) -> void:
	get_combatant(owner_side).remove_pending_effect(effect)


## 両陣営のHPから勝者（Side）を決める。英雄のHPが0なら、敵のHPも0（相打ち）でも英雄の敗北。どちらのHPも残っていれば null。
static func decide_winner(hero_hp: int, enemy_hp: int) -> Variant:
	if hero_hp == 0:
		return Side.ENEMY
	return Side.HERO if enemy_hp == 0 else null


## 候補を作る乱数が使えるか（戦闘の乱数が状態を取り出せる型か）。
func can_peek_candidates() -> bool:
	return _random is DeterministicRandom


## 戦闘の乱数の状態を写した別の乱数で候補を作る。戦闘の乱数は進めない。
## 戦闘の乱数が DeterministicRandom でない場合（状態を写せない）は、エラーにして空の配列を返す。
func peek_candidates(effect: CardEffect, usage: Usage) -> Array:
	if not can_peek_candidates():
		push_error("候補を出すカードには、状態を取り出せる乱数（DeterministicRandom）が必要です。")
		return []
	var deterministic: DeterministicRandom = _random
	return effect.create_candidates(usage, DeterministicRandom.from_state(deterministic.get_state())).duplicate()


# 決着していなければ段に入ったことを通知して true を返す。
func _try_enter_stage(stage: int) -> bool:
	if is_over():
		return false
	stage_starting.emit(stage)
	return true


# 候補を出すカードなら、支払いの確定の前に、提示と同じ状態から同じ順に戦闘の乱数で候補を作り直す（乱数はここで進む）。
# すべて合法と確定してから消費する（不正な要求では何も変わらない）ので、作り直した候補が提示と一致しなかったら、乱数を戻してからエラーにする。
# 合法性の判定からここまでに乱数を消費する処理はないので、一致しないのは効果の実装の誤り。
# 一致したら空文字、しなかったら理由を返す。
func _confirm_candidates(usage: Usage) -> String:
	if not usage.used.effect.is_candidate_effect():
		return ""
	# 合法性の判定で候補を作れているので、乱数は状態を取り出せる型。
	var random: DeterministicRandom = _random
	var saved: RandomState = random.get_state()
	var confirmed: Array = usage.used.effect.create_candidates(usage, random)
	if confirmed != usage.candidates:
		random.restore(saved)
		return "確定のときに作り直した候補が、提示した候補と一致しません。"
	return ""


# 解決順の段。どの段でも、勝敗が決まった時点で以降の段に進まない。
# 勝敗はダメージを適用するたびに判定する。決着後の使用は合法性の判定で拒否しているので、支払い確定の段には必ず入る。
func _resolve_stages(usage: Usage) -> void:
	stage_starting.emit(ResolutionStage.PAYMENT)
	usage.user.pay(usage.used, usage.paid)

	if not _try_enter_stage(ResolutionStage.CARD_BODY):
		return

	_resolve_body(usage)
	_consume_by_play(usage)

	# 強化マナ（支払い順）・刻印は、それぞれの仕組みを入れるときに各段で解決する。今は解決するものがない。
	if not _try_enter_stage(ResolutionStage.ENHANCED_MANA) or not _try_enter_stage(ResolutionStage.AFTER_PLAY_TRIGGERS):
		return

	_resolve_after_play_triggers(usage)
	_try_enter_stage(ResolutionStage.INSCRIPTIONS)


# カード使用後の誘発：使った陣営の特性を持つ順に呼ぶ。途中で決着したら、残りは呼ばない。
# 状態を変えた（誘発した）特性は、その使用の記録に残す。
func _resolve_after_play_triggers(usage: Usage) -> void:
	var user: Combatant = usage.user
	for trait_instance in user.traits:
		if is_over():
			return
		var context := TraitContext.new(self, usage.user_side)
		trait_instance.on_after_play(usage, context)
		context.close()
		if context.has_operated:
			user.turn_record.add_triggered_trait(trait_instance)


func _resolve_body(usage: Usage) -> void:
	var context := EffectContext.new(self, usage)
	usage.used.effect.resolve(usage, context)
	# 解決の後に効果がこのコンテキストで状態を変えられないようにする。
	context.close()


# 本体を解決し終えた使用で消費する、使う陣営の待機効果を取り除く（基本補助の「次のカード1枚で消費」など）。決着していれば何もしない。
func _consume_by_play(usage: Usage) -> void:
	if is_over():
		return
	var user: Combatant = usage.user
	# 使用の解決を受けるフック（点火の返却・戦火の加算の増加・守護の誓いのバリアなど）。フックが付け替えた効果も、次の消費の判定に入る。
	for effect in _reacting_pending_effects(user):
		_run_hook(usage.user_side, effect, func(hook_context: PendingEffectContext) -> void:
			effect.on_play_resolved(usage, hook_context))
	if is_over():
		return
	for effect in _reacting_pending_effects(user):
		if effect.is_consumed_by(usage):
			user.remove_pending_effect(effect)


# 陣営の待機効果のうち、今反応させるものを付けた順に写して返す（フックの途中で一覧が変わっても順番に回せるように）。
# 使用の解決中なら、その使用で付いたものを除く。
func _reacting_pending_effects(owner_combatant: Combatant) -> Array[PendingEffect]:
	var result: Array[PendingEffect] = []
	for effect in owner_combatant.pending_effects:
		if not _is_resolving_play or owner_combatant.added_in_play_of(effect) != _play_serial:
			result.append(effect)
	return result


# 陣営が出す値1件への、待機効果の修正（倍率と加算の合計）と、この値で消費する待機効果を集める。状態は変えない。
# 待機効果が負の加算・負の倍率を返した場合は、エラーにして、その修正は使わない。
# {total: OutgoingTotal, consumed: Array[PendingEffect]} を返す。
func _collect_modifications(owner_side: int, value: OutgoingValue) -> Dictionary:
	var multipliers: Array[int] = []
	var addition: int = 0
	var consumed: Array[PendingEffect] = []
	for effect in _reacting_pending_effects(get_combatant(owner_side)):
		var modification: OutgoingModification = effect.modify_outgoing(value)
		if modification.addition < 0:
			push_error("待機効果 %s が負の加算を返しました。" % effect.key())
			continue
		if modification.multiplier_percent != null:
			if modification.multiplier_percent < 0:
				push_error("待機効果 %s が負の倍率を返しました。" % effect.key())
				continue
			multipliers.append(modification.multiplier_percent)
		addition += modification.addition
		if modification.consume:
			consumed.append(effect)
	return {"total": OutgoingTotal.new(multipliers, addition), "consumed": consumed}


func _remove_pending_effects(owner_side: int, effects: Array[PendingEffect]) -> void:
	for effect in effects:
		remove_pending_effect(owner_side, effect)


# 受けた陣営の待機効果に、決着しなかったダメージを通知する。途中で決着したら、残りには通知しない。
func _notify_damage_taken(target: int, context: DamageContext, result: DamageResult) -> void:
	for effect in _reacting_pending_effects(get_combatant(target)):
		_run_hook(target, effect, func(hook_context: PendingEffectContext) -> void:
			effect.on_damage_taken(context, result, hook_context))


# 待機効果のフックを1つ呼ぶ。決着後や、先に呼んだフックで取り除かれた待機効果には呼ばない。
# フックの間だけ有効な操作（PendingEffectContext）を渡し、終わったら無効にする。
func _run_hook(owner_side: int, effect: PendingEffect, hook: Callable) -> void:
	if is_over() or not get_combatant(owner_side).contains_pending_effect(effect):
		return
	var context := PendingEffectContext.new(self, owner_side, effect)
	hook.call(context)
	context.close()


# 自ターン開始の処理：通常の抽選 → 待機効果の自ターン開始のフック（追加抽選など）→ 次の自ターン開始が期限の待機効果の失効。
# 乱数は通常の抽選、フックの中の抽選の順に消費する。
func _start_turn(side: int) -> void:
	_turn_start_play_serial = _play_serial
	var combatant: Combatant = get_combatant(side)
	var drawn: Array[Mana] = []
	for i in combatant.draw_count:
		drawn.append(_draw_one(combatant))
	# 直前の相手ターン終了時のバリアを持ち越させる待機効果があれば、そのバリアを残す（失効は下で行うので1回だけ）。
	var kept_barrier: int = 0
	for effect in combatant.pending_effects:
		if effect.expiry() == PendingEffectExpiry.OWNER_NEXT_TURN_START and effect.carries_barrier():
			kept_barrier = combatant.barrier
	combatant.start_turn(drawn, kept_barrier)

	# 失効させるのは自ターン開始の時点で付いていたものだけ（フックで新たに付いたものは、その次の自ターン開始まで残す）。
	var expiring: Array[PendingEffect] = []
	for effect in combatant.pending_effects:
		if effect.expiry() == PendingEffectExpiry.OWNER_NEXT_TURN_START:
			expiring.append(effect)
	for effect in _reacting_pending_effects(combatant):
		_run_hook(side, effect, func(hook_context: PendingEffectContext) -> void:
			effect.on_owner_turn_started(hook_context))

	_remove_pending_effects(side, expiring)


# 戦闘開始時の特性のフック（持つ順）。
func _start_traits(side: int) -> void:
	for trait_instance in get_combatant(side).traits:
		var context := TraitContext.new(self, side)
		trait_instance.on_battle_start(context)
		context.close()


# 陣営の袋から1個引き、当ターン抽選分の実マナにする。
func _draw_one(combatant: Combatant) -> Mana:
	var mana := Mana.new(_next_mana_id, combatant.bag.draw(_random), false)
	_next_mana_id += 1
	return mana
