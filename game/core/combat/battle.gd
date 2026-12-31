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

## 特殊マナ・袋改変で起きたこと（起きた順）。読み取り用の写しで、書き換えても戦闘は変わらない。
var mana_events: Array[ManaEvent]:
	get:
		return _mana_events.duplicate()

var _random: RandomSource
var _next_mana_id: int = 1
var _mana_events: Array[ManaEvent] = []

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
	copy._mana_events = _mana_events.duplicate()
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
	var total: OutgoingTotal = modification["total"]
	var target_combatant: Combatant = get_combatant(target)
	var barrier_before: int = target_combatant.barrier
	var result: DamageResult = DamageResolver.apply(target_combatant, amount, _with_extra_piercing(context, total.piercing), total, _is_nullified(target, context, body))
	_remove_pending_effects(context.source, modification["consumed"])
	winner = decide_winner(hero.hp, enemy.hp)

	# ターン内の履歴：受けた側のHPの減少、相手のバリアを割り切ったこと（M4-SIM-002 の条件）。
	if result.hp_damage > 0:
		target_combatant.turn_record.add_hp_lost(result.hp_damage)
	if context.source != target and barrier_before > 0 and target_combatant.barrier == 0:
		get_combatant(context.source).turn_record.mark_enemy_barrier_broken()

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
		_react_counter(target, context, result)
	return result


# 反撃値（M4-SIM-002）：反撃値を持つ陣営が相手の直接攻撃をバリアで受けたら、受けた量（反撃値まで）を、バリアを無視した独立のダメージで返し、反撃値を減らす。
# 返すダメージは直接攻撃ではないので、反撃への反応（再帰）は起きない。
func _react_counter(target: int, context: DamageContext, result: DamageResult) -> void:
	var target_combatant: Combatant = get_combatant(target)
	if target_combatant.counter <= 0 or is_over() or context.source == target or not context.is_direct_attack() or result.barrier_damage < 1:
		return
	var amount: int = mini(result.barrier_damage, target_combatant.counter)
	target_combatant.spend_counter(amount)
	var returned: DamageContext = DamageContext.create(target, null, DamageOrigin.INDEPENDENT, DamageMitigation.IGNORE_BARRIER)
	if returned != null:
		apply_damage(context.source, amount, returned, null)


# 待機効果による貫通の加算（穿孔）を足した文脈。通常ダメージだけが対象（バリア無視は全量が通る）。加算がなければ同じ文脈を返す。
func _with_extra_piercing(context: DamageContext, extra: int) -> DamageContext:
	if extra <= 0 or context.mitigation != DamageMitigation.NORMAL:
		return context
	return DamageContext.create(context.source, context.source_playable, context.origin, context.mitigation, context.piercing + extra)


## 受ける陣営の待機効果が、このダメージを完全に無効にするか（自分自身へのダメージは対象外）。
func _is_nullified(target: int, context: DamageContext, body: Usage) -> bool:
	if context.source == target:
		return false
	for effect in _reacting_pending_effects(get_combatant(target)):
		if effect.nullifies_damage(context, body):
			return true
	return false


## 陣営がバリアを得る。得た量はターン内の履歴の合計にも足す。body はバリアを出したカード・固有行動の本体の使用（本体によらないバリアでは null）。
## 実際に得た量（待機効果の修正後）を返す。
func gain_barrier(side: int, amount: int, body: Usage) -> int:
	var modification: Dictionary = _collect_modifications(side, OutgoingValue.new(OutgoingValueKind.BARRIER, amount, body, null))
	var total: OutgoingTotal = modification["total"]
	var gained: int = total.apply(amount)
	var combatant: Combatant = get_combatant(side)
	combatant.gain_barrier(gained)
	combatant.turn_record.add_barrier_gained(gained)
	_remove_pending_effects(side, modification["consumed"])
	return gained


## 手番の陣営が袋から1個追加で引き、当ターン抽選分として使えるマナに加える。手番でない陣営を指定した場合は、エラーにして何もしない。
## 爆弾を引いたら、その1枠を消費して爆発し、使えるマナは増えない。
## preferred_face を指定すると、袋にその面（赤・青・黄・白）の個体があればその1個を（複数なら一様ランダムに）引く
## （調律の特殊強化）。爆弾は指定できず、袋にない面なら通常の抽選にする。
func draw_mana(side: int, preferred_face: int = -1) -> void:
	if side != active_side:
		push_error("追加で引けるのは手番の陣営だけです。")
		return
	var mana: Mana = _draw_one(side, preferred_face)
	if mana != null:
		active.add_drawn_mana(mana)
	# 循環制：追加抽選があったら、手札にある間に追加抽選があればコスト0になるカード（響き札）はこのターンコスト0にする。
	var column: CardColumn = active.column
	if column != null:
		for card in active.playables:
			if card.effect != null and card.effect.frees_after_extra_draw():
				column.mark_free(card.key)


## 手番の陣営の袋から、指定の面（赤・青・黄・白）を引けるか（袋が空なら補充した後の中身で見る）。調律の特殊強化の選択肢に使う。判定だけで、状態も乱数も変えない。
func can_draw_face(side: int, face: int) -> bool:
	if face == BagToken.BOMB or not ManaColor.is_face(face):
		return false
	return get_combatant(side).bag.contents_after_refill().any(func(t: int) -> bool: return BagToken.face(t) == face)


## 入替（M4-SIM-002）：陣営のデッキ最上と最下を入れ替え、転位したカードの受け手を解決する。列がない・デッキが2枚未満なら何も起きない。
func column_swap_ends(side: int) -> void:
	var column: CardColumn = get_combatant(side).column
	if column != null:
		_resolve_column_move(side, column.swap_ends())


## 整列（M4-SIM-002）：デッキの上 count 枚を、keys（上から）の順に並べ替える。
func column_reorder_top(side: int, count: int, keys: Array) -> void:
	var column: CardColumn = get_combatant(side).column
	if column != null:
		_resolve_column_move(side, column.reorder_top(count, keys))


## 底送り（M4-SIM-002）：使用済みの1枚をデッキの底へ送る。
func column_send_to_bottom(side: int, key: Variant) -> void:
	var column: CardColumn = get_combatant(side).column
	if column != null:
		_resolve_column_move(side, column.send_to_bottom(key))


## 再演（M4-SIM-002）：使用済みを全て、使用した順の逆順でデッキトップへ。
func column_replay(side: int) -> void:
	var column: CardColumn = get_combatant(side).column
	if column != null:
		_resolve_column_move(side, column.replay())


## サーチ（M4-SIM-002）：デッキからこのカードを手札へ入れる（転位ではない）。
func column_search(side: int, keys: Array) -> void:
	var combatant: Combatant = get_combatant(side)
	if combatant.column == null:
		return
	for card in combatant.column.take_from_deck(keys):
		combatant.add_playable(card)


## このカードをデッキから手札へ戻す（トップから外れた連環）。戻したら true。デッキにないか列がなければ false。
func column_return_to_hand(side: int, card: Playable) -> bool:
	var combatant: Combatant = get_combatant(side)
	if combatant.column == null or not combatant.column.has_in_deck(card.key):
		return false
	combatant.add_playable(combatant.column.take_from_deck([card.key])[0])
	return true


## 爆撃：対象陣営の現在の袋の、爆弾でない1個を一様ランダムに爆弾へ置き換える（位置は保つ。予約袋は対象外）。
## 置き換えたら true。使えない（置き換える個体がない・爆弾の同時保有上限に達している）なら false。
func place_bomb(target_side: int, strong: bool) -> bool:
	if bomb_placement_error(target_side) != "":
		return false
	var bag: ManaBag = get_combatant(target_side).bag
	var indexes: Array[int] = bag.non_bomb_indexes()
	var index: int = indexes[_random.next_below(indexes.size())]
	var before: int = bag.tokens()[index]
	var after: int = BagToken.bombed(before, strong)
	bag.replace_at(index, after)
	var event := ManaEvent.new(ManaEvent.Kind.BOMB_PLACED, target_side)
	event.from_token = before
	event.to_token = after
	_mana_events.append(event)
	return true


## 粉砕：対象陣営の現在の袋の1個を一様ランダムに破壊する（補充用構成からも取り除く）。破壊したら、その個体のトークン。破壊できなければ -1。
## 破壊したことを特殊マナの出来事に残す。
func destroy_bag_mana(target_side: int) -> int:
	var token: int = get_combatant(target_side).bag.destroy_random(_random)
	if token >= 0:
		var event := ManaEvent.new(ManaEvent.Kind.BAG_DESTROYED, target_side)
		event.from_token = token
		_mana_events.append(event)
	return token


## 爆撃を使えない理由（置き換える個体がない・上限に達している）。使えるなら空文字。判定だけで、状態も乱数も変えない。
func bomb_placement_error(target_side: int) -> String:
	return get_combatant(target_side).bag.bomb_placement_error()


## 三原色：陣営の現在の袋の、赤・青・黄の通常のマナ1個を一様ランダムに白へ置き換える（個数は増えず、位置は保つ）。
## 袋が空なら先に補充用構成で補充する。persist なら補充用構成の対応する1個も白にして、この戦闘の補充にも維持する。
## 通常のマナがなければ（白・爆弾だけ）白化は省略して false。
func whiten_random(side: int, persist: bool) -> bool:
	var bag: ManaBag = get_combatant(side).bag
	bag.refill_if_empty(_random)
	var indexes: Array[int] = bag.normal_indexes()
	if indexes.is_empty():
		return false
	var index: int = indexes[_random.next_below(indexes.size())]
	var before: int = bag.tokens()[index]
	var after: int = BagToken.whitened(before)
	bag.replace_at(index, after)
	if persist:
		bag.replace_in_composition(before, after)
		bag.replace_in_reserve(before, after)
	var event := ManaEvent.new(ManaEvent.Kind.WHITENED, side)
	event.from_token = before
	event.to_token = after
	event.persists = persist
	_mana_events.append(event)
	return true


## 再編：陣営の現在の袋の、この位置の個体を指定の通常色へ変える。同じ個体の位置を保ち（再シャッフルしない）、
## 補充用構成の対応する1個も同じ色へ変えて、この戦闘の以降の補充にも反映する。予約袋があれば対応する個体の色も更新する。
## 袋が空なら先に補充用構成で補充する。通常色のマナは別の色へだけ変えられ、爆弾・白は任意の通常色へ変えられる。
## 変えたら true。位置・色が不正なら何もせず false。
func reorganize(side: int, index: int, color: int) -> bool:
	var bag: ManaBag = get_combatant(side).bag
	bag.refill_if_empty(_random)
	var tokens: Array[int] = bag.tokens()
	if index < 0 or index >= tokens.size() or not ManaColor.is_defined(color):
		return false
	var before: int = tokens[index]
	if BagToken.is_normal(before) and BagToken.face(before) == color:
		return false
	var after: int = BagToken.recolored(before, color)
	bag.replace_at(index, after)
	bag.replace_in_composition(before, after)
	bag.replace_in_reserve(before, after)
	var event := ManaEvent.new(ManaEvent.Kind.REORGANIZED, side)
	event.from_token = before
	event.to_token = after
	_mana_events.append(event)
	return true


## 調律：手番の陣営の使えるマナのうち、このIDの1個を指定の色へ変える（持ち越しの資格・強化・並びはそのまま）。
## 元と同じ色・存在しないIDなら何もせず false。白は赤・青・黄のどれにも変えられる。
func retune(side: int, mana_id: int, color: int) -> bool:
	if side != active_side or not ManaColor.is_defined(color):
		return false
	var combatant: Combatant = get_combatant(side)
	var target: Mana = null
	for mana in combatant.available_mana:
		if mana.id == mana_id:
			target = mana
			break
	if target == null or target.color == color:
		return false
	combatant.replace_available_mana(target, target.with_color(color))
	var event := ManaEvent.new(ManaEvent.Kind.TUNED, side)
	event.from_color = target.color
	event.to_color = color
	_mana_events.append(event)
	return true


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


# 列の操作で起きたことの受け手を解決する：転位したカード（起きた順）→使用済みから戻ったカード→トップから外れたカード。
# 受け手はデッキにあるカード自身の効果。途中で決着したら、残りは解決しない。
func _resolve_column_move(side: int, move: Dictionary) -> void:
	var context := ColumnReceiverContext.new(self, side)
	for card: Playable in move["moved"]:
		if is_over():
			break
		card.effect.on_shifted(context, card)
	for card: Playable in move["returned"]:
		if is_over():
			break
		card.effect.on_returned_from_used(context, card)
	var left_top: Playable = move["left_top"]
	if left_top != null and not is_over():
		left_top.effect.on_left_deck_top(context, left_top)
	context.close()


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
	usage.user.pay(usage.used, usage.paid, usage.paid_colors)
	if usage.substituted_slots > 0:
		usage.user.pay_substitute(usage.substitute_kind, usage.substituted_slots)
	# 循環制：この使用の支払い結果（色数条件が数える色・コスト0で使ったか）を、使用済みの表示と条件のために残す。
	var column: CardColumn = usage.user.column
	if column != null:
		column.set_payment(usage.used.key, usage.counted_colors, column.is_free(usage.used.key))

	if not _try_enter_stage(ResolutionStage.CARD_BODY):
		return

	_resolve_body(usage)
	_consume_by_play(usage)

	# 強化マナ（支払い順）。刻印は、その仕組みを入れるときに解決する。今は解決するものがない。
	if not _try_enter_stage(ResolutionStage.ENHANCED_MANA):
		return
	_resolve_enhanced_mana(usage)
	if not _try_enter_stage(ResolutionStage.AFTER_PLAY_TRIGGERS):
		return

	_resolve_after_play_triggers(usage)
	if _try_enter_stage(ResolutionStage.INSCRIPTIONS):
		_resolve_inscription(usage)


# 使用した強化マナを支払い順に解決する：攻撃強化は通常4ダメージ、防御強化はバリア4。
# どちらもカード本体とは独立した発生源で、本体への修正（増幅・戦火など）も次のカードへの加算も受けず、直接攻撃にも当たらない。
# 途中で決着したら、残りは解決しない。支払いに使った実マナは、返却されても強化を保つので、再び支払えばまた発動する。
func _resolve_enhanced_mana(usage: Usage) -> void:
	for mana in usage.paid:
		if is_over():
			return
		match mana.enhancement:
			ManaEnhancement.ATTACK:
				var context: DamageContext = DamageContext.create(usage.user_side, null, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)
				var result: DamageResult = apply_damage(Side.other(usage.user_side), ManaEnhancement.ATTACK_DAMAGE, context, null)
				var event := ManaEvent.new(ManaEvent.Kind.ENHANCED_ATTACK, usage.user_side)
				event.amount = ManaEnhancement.ATTACK_DAMAGE
				event.damage = result
				_mana_events.append(event)
			ManaEnhancement.DEFENSE:
				var combatant: Combatant = usage.user
				combatant.gain_barrier(ManaEnhancement.DEFENSE_BARRIER)
				combatant.turn_record.add_barrier_gained(ManaEnhancement.DEFENSE_BARRIER)
				var event := ManaEvent.new(ManaEvent.Kind.ENHANCED_BARRIER, usage.user_side)
				event.amount = ManaEnhancement.DEFENSE_BARRIER
				_mana_events.append(event)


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


# 刻印の判定・解決：使った陣営が刻印を持ち、この自ターンにまだ発動しておらず、条件を満たしていれば、効果を解決する。
# 発動の記録は効果の解決の前に残す（効果で決着しても記録は残る）。刻印の効果では、再び刻印を判定しない（判定はこの段の1回だけ）。
func _resolve_inscription(usage: Usage) -> void:
	var user: Combatant = usage.user
	var inscription: CombatInscription = user.inscription
	if inscription == null or user.turn_record.inscription_fired or not inscription.condition.is_met(usage):
		return
	user.turn_record.add_inscription_fired(inscription)
	var context := InscriptionContext.new(self, usage.user_side)
	inscription.effect.resolve(context)
	context.close()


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
	var piercing: int = 0
	var reduction: int = 0
	var consumed: Array[PendingEffect] = []
	for effect in _reacting_pending_effects(get_combatant(owner_side)):
		var modification: OutgoingModification = effect.modify_outgoing(value)
		if modification.addition < 0:
			push_error("待機効果 %s が負の加算を返しました。" % effect.key())
			continue
		if modification.piercing < 0 or modification.reduction < 0:
			push_error("待機効果 %s が負の貫通・減算を返しました。" % effect.key())
			continue
		if modification.multiplier_percent != null:
			if modification.multiplier_percent < 0:
				push_error("待機効果 %s が負の倍率を返しました。" % effect.key())
				continue
			multipliers.append(modification.multiplier_percent)
		addition += modification.addition
		piercing += modification.piercing
		reduction += modification.reduction
		if modification.consume:
			consumed.append(effect)
	return {"total": OutgoingTotal.new(multipliers, addition, piercing, reduction), "consumed": consumed}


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
	# 直前の相手ターン終了時のバリアを持ち越させる待機効果があれば、そのバリアを残す（失効は下で行うので1回だけ）。
	var kept_barrier: int = 0
	var carries: bool = false
	for effect in combatant.pending_effects:
		if effect.expiry() == PendingEffectExpiry.OWNER_NEXT_TURN_START and effect.carries_barrier():
			kept_barrier = combatant.barrier
			carries = true
	# 半減する陣営（M4-SIM-002）は、バリアと反撃値を半分（端数切り上げ）残す。バリアの持ち越し（結界展延）はその半減を防ぐ。
	var kept_counter: int = 0
	if combatant.halves_barrier:
		if carries:
			kept_counter = combatant.counter
		else:
			kept_barrier = _half_up(combatant.barrier)
			kept_counter = _half_up(combatant.counter)
	# 旧バリアは自ターン開始で失効するので、抽選より先に戻す（爆弾の爆発は、持ち越したバリアだけが軽減する）。
	combatant.start_turn([], kept_barrier, kept_counter)
	for i in combatant.draw_count:
		if is_over():
			break
		var drawn: Mana = _draw_one(side)
		if drawn != null:
			combatant.add_drawn_mana(drawn)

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


# 陣営の袋から1個引き、当ターン抽選分の実マナにする。爆弾を引いたら、抽選枠1個を消費して爆発し、マナは増えない（null）。
# preferred_face が袋にあれば、その面の個体を引く（調律の特殊強化）。
func _draw_one(side: int, preferred_face: int = -1) -> Mana:
	var bag: ManaBag = get_combatant(side).bag
	var token: int
	if preferred_face >= 0 and can_draw_face(side, preferred_face):
		token = bag.draw_face(preferred_face, _random)
	else:
		token = bag.draw(_random)
	if BagToken.is_bomb(token):
		_explode(side, token)
		return null
	var mana := Mana.new(_next_mana_id, BagToken.face(token), false, BagToken.enhancement(token))
	_next_mana_id += 1
	return mana


# 抽選された爆弾の爆発：引いた陣営に、相手を発生源とする独立の通常ダメージを与える（バリアが先に軽減する）。
# カード攻撃ではないので、迎撃・受け流しなど「相手の攻撃カード」を条件にする効果は起動しない。
func _explode(side: int, token: int) -> void:
	if is_over():
		return
	var amount: int = BagToken.STRONG_BOMB_DAMAGE if BagToken.is_strong_bomb(token) else BagToken.BOMB_DAMAGE
	var context: DamageContext = DamageContext.create(Side.other(side), null, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)
	var event := ManaEvent.new(ManaEvent.Kind.BOMB_EXPLODED, side)
	event.from_token = token
	event.amount = amount
	event.damage = apply_damage(side, amount, context, null)
	_mana_events.append(event)


# 半分（端数切り上げ）。
static func _half_up(value: int) -> int:
	@warning_ignore("integer_division")
	return (value + 1) / 2
