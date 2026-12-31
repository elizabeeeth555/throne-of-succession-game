class_name Combatant
extends RefCounted
## 戦闘中の陣営1つの状態。外部からは読み取りだけで、更新は Battle の操作を通して行う。

## 残りHP。0未満にはならない。
var hp: int = 0
var barrier: int = 0
## 反撃値（M4-SIM-002）。バリアで受けた直接攻撃のダメージを返すと減る。本編の戦闘では常に0。
var counter: int = 0
## 回復で超えない最大HP。
var max_hp: int = 0
## 次の自ターン開始時にバリアと反撃値を半減（端数切り上げ）するか。
var halves_barrier: bool = false
## 使えるもの（手札のカード、または固有行動）。ドローはなく、戦闘中は変わらない。読み取り専用。
var playables: Array[Playable] = []
## 陣営の特性（持つ順に誘発させる）。戦闘中は変わらない。読み取り専用。
var traits: Array[CombatantTrait] = []
## 陣営の刻印。戦闘中は変わらない。持たなければ null。
var inscription: CombatInscription = null
## 自ターン開始時に袋から引く個数（抽選数）。
var draw_count: int = 0
## 自ターン終了時にマナプールへ保存できる最大個数（プール上限）。
var max_pool_size: int = 0
var bag: ManaBag = null
## 今の自ターンに支払いへ使えるマナ（持ち越し分＋当ターン抽選分）。相手ターン中は空。読み取り専用の写しで、書き換えても陣営の状態は変わらない。
var available_mana: Array[Mana]:
	get:
		return _read_only(_available_mana)
## 自ターン終了時に保存し、次の自ターン開始を待っているマナ。読み取り専用の写し。
var pool: Array[Mana]:
	get:
		return _read_only(_pool)
## 付いている待機効果（付けた順）。同じキーのものは1つだけ。読み取り専用の写し。
var pending_effects: Array[PendingEffect]:
	get:
		return _read_only(_pending_effects)
## 直近の自ターンの履歴。次の自ターン開始で消す。
var turn_record: TurnRecord = TurnRecord.new()
## デッキ・使用済みなど手札以外のカードの置き場（M4-SIM-002の循環制）。なければ null（本編の戦闘・敵）。
var column: CardColumn = null

var _available_mana: Array[Mana] = []
var _pool: Array[Mana] = []
var _pending_effects: Array[PendingEffect] = []
# この自ターンに使ったもの（キー→true）。
var _used: Dictionary = {}
# 待機効果を付けたときの使用の通し番号（効果の参照→番号）。付けた使用自身に反応させないために使う。
var _added_in_play: Dictionary = {}


## 戦闘開始時の陣営を作る。setup が不正なら push_error して null を返す。
## random は順列を公開する袋の順列を確定させる乱数。null なら構成の並びのまま（途中の状態から組み立てるとき。上書きされる）。
static func create(setup: CombatantSetup, random: RandomSource) -> Combatant:
	if setup == null:
		push_error("陣営の条件が指定されていません。")
		return null
	if setup.hp <= 0:
		push_error("初期HPは1以上です：%d" % setup.hp)
		return null
	# 抽選数が0では、自ターンに使えるマナが持ち越し分しかなくなる。陣営の値はどれも1以上。
	if setup.draw_count <= 0:
		push_error("抽選数は1以上です：%d" % setup.draw_count)
		return null
	if setup.max_pool_size < 0:
		push_error("プール上限が負です：%d" % setup.max_pool_size)
		return null
	if setup.playables.is_empty() or setup.playables.has(null):
		push_error("使えるもの（カード・固有行動）が必要です。")
		return null
	var keys: Dictionary = {}
	for playable in setup.playables:
		keys[playable.key] = true
	if keys.size() != setup.playables.size():
		push_error("使えるものに同じIDのものがあります。")
		return null
	if setup.traits.has(null):
		push_error("特性に null があります。")
		return null

	var combatant := Combatant.new()
	combatant.hp = setup.hp
	combatant.max_hp = setup.max_hp if setup.max_hp > 0 else setup.hp
	combatant.halves_barrier = setup.halves_barrier
	combatant.draw_count = setup.draw_count
	combatant.max_pool_size = setup.max_pool_size
	combatant.playables = setup.playables.duplicate()
	combatant.playables.make_read_only()
	combatant.traits = setup.traits.duplicate()
	combatant.traits.make_read_only()
	combatant.inscription = setup.inscription
	if not setup.reveal_bag_sequence:
		combatant.bag = ManaBag.create(setup.bag_composition)
	elif random == null:
		combatant.bag = ManaBag.create_ordered(setup.bag_composition, setup.draw_count, setup.bag_composition)
	else:
		combatant.bag = ManaBag.create_shuffled(setup.bag_composition, setup.draw_count, random)
	if combatant.bag == null:
		return null
	return combatant


## 途中の状態の陣営を作る（Battle を途中の状態から組み立てるときに使う）。不正なら push_error して null を返す。
## 使えるもの・袋の補充用構成・抽選数・プール上限は setup から、HPはその場の値を使う。
## bag_contents は袋に残っている中身（順列を公開する袋では、先頭が次に引く個体の順列）。
static func restore(
	setup: CombatantSetup,
	p_hp: int,
	p_barrier: int,
	p_available_mana: Array[Mana],
	p_pool: Array[Mana],
	p_used: Array,
	bag_contents: Array[int],
	p_pending_effects: Array[PendingEffect] = [],
) -> Combatant:
	var combatant: Combatant = create(setup, null)
	if combatant == null:
		return null
	if p_hp <= 0:
		push_error("HPは1以上です：%d" % p_hp)
		return null
	if p_barrier < 0:
		push_error("バリアが負です：%d" % p_barrier)
		return null
	combatant.hp = p_hp
	combatant.barrier = p_barrier
	combatant._available_mana.append_array(p_available_mana)
	combatant._pool.append_array(p_pool)
	for mana in combatant._pool:
		if mana.is_carried:
			push_error("持ち越したマナはプールに入れられません。")
			return null
	for id in p_used:
		if combatant.find_playable(id) == null:
			push_error("使用済みに指定した %s は使えるものにありません。" % str(id))
			return null
		combatant._used[id] = true

	# 順列を公開する袋では、袋の中身は先頭が次に引く個体の順列として扱う。
	# 注意：この復元経路では、保存時点で予約袋が未生成だった場合、順列が通常の袋より短いことがある。
	if setup.reveal_bag_sequence:
		combatant.bag = ManaBag.create_ordered(setup.bag_composition, setup.draw_count, bag_contents)
	else:
		combatant.bag = ManaBag.create(setup.bag_composition, bag_contents)
	for effect in p_pending_effects:
		if effect == null:
			push_error("待機効果に null があります。")
			return null
		if not combatant.try_add_pending_effect(effect):
			push_error("同じキーの待機効果 %s が複数あります。" % effect.key())
			return null
	return combatant


## 陣営の状態をそのまま写した別の陣営を作る（Battle.fork）。写した後は、どちらを変えてももう一方は変わらない。
## 待機効果・使えるもの・特性は不変の値なので、同じものを共有する。
func copy() -> Combatant:
	var result := Combatant.new()
	result.hp = hp
	result.barrier = barrier
	result.counter = counter
	result.max_hp = max_hp
	result.halves_barrier = halves_barrier
	result.draw_count = draw_count
	result.max_pool_size = max_pool_size
	result.playables = playables
	result.traits = traits
	result.inscription = inscription
	result.bag = bag.copy()
	result._used = _used.duplicate()
	result._available_mana = _available_mana.duplicate()
	result._pool = _pool.duplicate()
	result._pending_effects = _pending_effects.duplicate()
	result._added_in_play = _added_in_play.duplicate()
	result.turn_record = turn_record.copy()
	result.column = column.copy() if column != null else null
	return result


## 次の自ターン開始で引く個数：通常の抽選数に、確定している追加抽選の権利（PendingEffect.scheduled_extra_draws）を足した値。
## 順列表示で、次回抽選個体として強調する数に使う。
func next_turn_draw_count() -> int:
	var extra: int = 0
	for effect in _pending_effects:
		if effect.expiry() == PendingEffectExpiry.OWNER_NEXT_TURN_START:
			extra += effect.scheduled_extra_draws()
	return draw_count + extra


## このキーの待機効果が付いているか。
func has_pending_effect(key: String) -> bool:
	for effect in _pending_effects:
		if effect.key() == key:
			return true
	return false


## 付けたときの使用の通し番号。付いていなければ 0。
func added_in_play_of(effect: PendingEffect) -> int:
	return _added_in_play.get(effect.get_instance_id(), 0)


## 使えるもののうち、この値が指すもの。なければ null。
func find_playable(id: Variant) -> Playable:
	for playable in playables:
		if typeof(playable.key) == typeof(id) and playable.key == id:
			return playable
	return null


## これを今の自ターンで既に使ったか。使用制限が「自ターン1回」のもの（カード）は、使ったらその自ターンはもう使えない。
func is_used(id: Variant) -> bool:
	return _used.has(id)


## 自ターン開始の処理。旧バリア・使用済みの状態・前の自ターンの履歴を戻し、保存マナを持ち越し分として加えてから新たに引く。
## kept_barrier は旧バリアのうち持ち越すバリア（結界展延）。
## kept_counter は旧反撃値のうち持ち越す反撃値（半減後の値。省略すれば0）。
func start_turn(drawn: Array[Mana], kept_barrier: int = 0, kept_counter: int = 0) -> void:
	barrier = kept_barrier
	counter = kept_counter
	_used.clear()
	turn_record.clear()
	for mana in _pool:
		_available_mana.append(mana.with_carried(true))
	_pool.clear()
	_available_mana.append_array(drawn)


## 使えるもの（手札）から、このキーのものを外す。外せたら true、なければ何もせず false。
## 手札の枚数が戦闘中に変わるのは、手札の入れ替え規則（HeroHandRule。戦闘シミュレーションの回数制など）を使うときだけ。
## 配列は作り直すので、この陣営を写した別の陣営（fork）には影響しない。
func remove_playable(key: Variant) -> bool:
	var rebuilt: Array[Playable] = []
	var found: bool = false
	for playable in playables:
		if playable.key == key:
			found = true
		else:
			rebuilt.append(playable)
	if not found:
		return false
	rebuilt.make_read_only()
	playables = rebuilt
	return true


## 使えるもの（手札）の末尾に1つ加える。同じキーのものが既にあれば、何もせず false。
func add_playable(playable: Playable) -> bool:
	for existing in playables:
		if existing.key == playable.key:
			return false
	var rebuilt: Array[Playable] = playables.duplicate()
	rebuilt.append(playable)
	rebuilt.make_read_only()
	playables = rebuilt
	return true


## 使えるマナのうち、この個体（同じ参照・同じ値）を別のマナに置き換える（調律。並びは保つ）。なければエラーにして何もしない。
func replace_available_mana(old_mana: Mana, new_mana: Mana) -> void:
	for i in _available_mana.size():
		if _available_mana[i].equals(old_mana):
			_available_mana[i] = new_mana
			return
	push_error("置き換えるマナが使えるマナにありません。")


## 自ターン中に効果で追加で引いたマナを、当ターン抽選分として使えるマナに加える。
func add_drawn_mana(mana: Mana) -> void:
	_available_mana.append(mana)


## 待機効果を付ける。同じキーの待機効果が付いていれば付けずに false を返す。
func try_add_pending_effect(effect: PendingEffect, added_in_play: int = 0) -> bool:
	if has_pending_effect(effect.key()):
		return false
	_pending_effects.append(effect)
	_added_in_play[effect.get_instance_id()] = added_in_play
	return true


## この待機効果（同じ参照）が付いているか。
## 待機効果は値で比べられる値なので、値の等価で探すと、消費して付け直した同じキー・同じ値の別の効果と取り違える。
## 1つ1つの効果は参照で区別する。
func contains_pending_effect(effect: PendingEffect) -> bool:
	for candidate in _pending_effects:
		if is_same(candidate, effect):
			return true
	return false


## この待機効果（同じ参照）を、別の効果に付け替える。付けた使用の通し番号は引き継ぐ（その使用の解決中に付いた効果が、付け替えで反応し始めない）。
## 付いていなければエラーにして何もしない。キーが違う効果にも付け替えられる（元のキーの効果は消える）。
func replace_pending_effect(old_effect: PendingEffect, new_effect: PendingEffect) -> void:
	for i in _pending_effects.size():
		if is_same(_pending_effects[i], old_effect):
			_pending_effects[i] = new_effect
			_added_in_play[new_effect.get_instance_id()] = _added_in_play.get(old_effect.get_instance_id(), 0)
			_added_in_play.erase(old_effect.get_instance_id())
			return
	push_error("付け替える待機効果が付いていません。")


## このキーの待機効果。付いていなければ null。
func find_pending_effect(key: String) -> PendingEffect:
	for effect in _pending_effects:
		if effect.key() == key:
			return effect
	return null


## 支払いに使った実マナを、使えるマナへ戻す（点火・還流）。持ち越しの資格など、マナの性質はそのまま。
## 同じ個体が既に使えるマナにあれば（同じ個体の二重返却）、戻さずに false。
func return_mana(mana: Mana) -> bool:
	for available in _available_mana:
		if available.id == mana.id:
			return false
	_available_mana.append(mana)
	return true


## マナプールの実マナを1個、IDで破壊する（剥奪）。なければ false。
func destroy_pool_mana(id: int) -> bool:
	for i in _pool.size():
		if _pool[i].id == id:
			_pool.remove_at(i)
			return true
	return false


## バリアを消費する（護壁解放）。今のバリアを超えては消費できない（エラーにして何もしない）。
func spend_barrier(amount: int) -> void:
	if amount < 0 or amount > barrier:
		push_error("今のバリアを超えて消費できません。")
		return
	barrier -= amount


## この待機効果（同じ参照）を取り除く。付いていなければ何もしない。値が等しい別の効果は取り除かない。
func remove_pending_effect(effect: PendingEffect) -> void:
	for i in _pending_effects.size():
		if is_same(_pending_effects[i], effect):
			_pending_effects.remove_at(i)
			_added_in_play.erase(effect.get_instance_id())
			return


## 条件に合う待機効果をすべて取り除く。
func remove_pending_effects(predicate: Callable) -> void:
	var kept: Array[PendingEffect] = []
	for effect in _pending_effects:
		if predicate.call(effect):
			_added_in_play.erase(effect.get_instance_id())
		else:
			kept.append(effect)
	_pending_effects = kept


## 自ターン終了の処理。選んだ当ターン抽選分だけをプールに残し、ほかは消滅させる。
func end_turn(saved: Array[Mana]) -> void:
	_pool.append_array(saved)
	_available_mana.clear()


## 支払いを確定する。マナを使えるマナから除き、使ったものを使用済みにして履歴に記録する。
func pay(used: Playable, paid: Array[Mana], paid_colors: Array[int] = []) -> void:
	for mana in paid:
		for i in _available_mana.size():
			if _available_mana[i].equals(mana):
				_available_mana.remove_at(i)
				break
	_used[used.key] = true
	turn_record.add_play(used, paid, paid_colors)


## 計算済みのダメージの結果（DamageResolver）を反映する。今のバリア・HPを超えて削ることはできない（エラーにして何もしない）。
func apply_damage(result: DamageResult) -> void:
	if result.barrier_damage < 0 or result.barrier_damage > barrier or result.hp_damage < 0 or result.hp_damage > hp:
		push_error("今のバリア・HPを超えて削ることはできません。")
		return
	barrier -= result.barrier_damage
	hp -= result.hp_damage


func gain_barrier(amount: int) -> void:
	barrier += amount


## 反撃値を得る。
func gain_counter(amount: int) -> void:
	counter += amount


## 反撃値を減らす（返した分）。今の反撃値を超えては減らせない（エラーにして何もしない）。
func spend_counter(amount: int) -> void:
	if amount < 0 or amount > counter:
		push_error("今の反撃値を超えて減らせません。")
		return
	counter -= amount


## HPを回復する（最大HPまで）。実際に回復した量を返す。
func heal(amount: int) -> int:
	var healed: int = clampi(amount, 0, maxi(max_hp - hp, 0))
	hp += healed
	return healed


## 代償の支払い（バリア・ライフ）を確定する。1枠につき SubstitutePayment.AMOUNT。
## ライフはHPの減少として履歴に記録する。足りなければ（合法性の判定を通っているので）エラーにして何もしない。
func pay_substitute(kind: int, slots: int) -> void:
	var total: int = slots * SubstitutePayment.AMOUNT
	match kind:
		SubstitutePayment.BARRIER:
			spend_barrier(total)
		SubstitutePayment.LIFE:
			if total >= hp:
				push_error("ライフが足りません。")
				return
			hp -= total
			turn_record.add_hp_lost(total)
		_:
			push_error("代償の方式が不正です：%d" % kind)


## バリアを指定の量に再設定する（得る・削るのではなく置き換える）。
func set_barrier(amount: int) -> void:
	if amount < 0:
		push_error("バリアが負です：%d" % amount)
		return
	barrier = amount


# 外へ渡す読み取り専用の写し。内部の配列を書き換えさせない。
static func _read_only(source: Array) -> Array:
	var copy: Array = source.duplicate()
	copy.make_read_only()
	return copy
