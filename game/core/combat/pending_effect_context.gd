class_name PendingEffectContext
extends ResolutionContext
## 待機効果のフック（on_damage_taken・on_owner_turn_started）で状態を変えるための操作。有効なのはフックの間だけ。

var _effect: PendingEffect


func _init(p_battle: Battle, p_owner: int, p_effect: PendingEffect) -> void:
	super(p_battle, p_owner)
	_effect = p_effect


## このフックを受けた待機効果を消費して取り除く。既に勝敗が決まっていれば何もしない。フックが終わった後に呼んだ場合はエラーにして何もしない。
func consume() -> void:
	if not _try_begin_operation():
		return
	_battle.remove_pending_effect(actor, _effect)


## 持ち主に待機効果を付ける（元の待機効果から次の段に引き継がれる、別のキーの効果）。
## 同じキーの待機効果が残っていれば付けない（重ならない）。既に勝敗が決まっていれば何もしない。付けたら true。
func add_pending_effect(effect: PendingEffect) -> bool:
	if effect == null:
		push_error("待機効果が指定されていません。")
		return false
	if not _try_begin_operation():
		return false
	return _battle.try_add_pending_effect(actor, effect)


## このキーの待機効果（持ち主に付いているもの）。付いていなければ null。
func find_pending_effect(key: String) -> PendingEffect:
	return _battle.get_combatant(actor).find_pending_effect(key)


## このフックを受けた待機効果を、別の待機効果に付け替える（値を変えながら続く効果）。付いた使用の通し番号は引き継ぐ。
## 既に勝敗が決まっていれば何もしない。フックが終わった後に呼んだ場合はエラーにして何もしない。
func replace(effect: PendingEffect) -> void:
	if effect == null:
		push_error("待機効果が指定されていません。")
		return
	if not _try_begin_operation():
		return
	_battle.get_combatant(actor).replace_pending_effect(_effect, effect)


## 持ち主の今のバリア。
func owner_barrier() -> int:
	return _battle.get_combatant(actor).barrier


## 持ち主から相手へダメージを与える。待機効果の反応なので、カード・固有行動の本体ではない（本体の使用も、使ったものも持たない）。
## したがって直接攻撃にならず、迎撃・受け流しなどの反応は起きない。履歴にも記録しない。
## 勝敗は適用のたびに判定される。適用した結果を返す。既に勝敗が決まっていれば、すべて0。
func deal_damage(amount: int, origin: int, mitigation: int) -> DamageResult:
	if amount < 0:
		push_error("ダメージの基礎値が負です：%d" % amount)
		return DamageResult.new()
	var context := DamageContext.create(actor, null, origin, mitigation)
	if context == null:
		return DamageResult.new()
	if not _try_begin_operation():
		return DamageResult.new()
	return _battle.apply_damage(Side.other(actor), amount, context, null)


## 持ち主がバリアを得る。カード・固有行動の本体によらない値なので、次のカードへの修正（基本補助の加算など）は乗らない。
## 得た量はターン内の履歴の合計にも足す。既に勝敗が決まっていれば何もしない。
func gain_barrier(amount: int) -> void:
	if amount < 0:
		push_error("バリアの基礎値が負です：%d" % amount)
		return
	if not _try_begin_operation():
		return
	_battle.gain_barrier(actor, amount, null)


## 持ち主の支払いに使った実マナを、使えるマナへ戻す。既に勝敗が決まっていれば何もしない。
## 同じ個体が既に戻っていれば（点火と還流の二重返却）、戻さずに false。戻したら true。
func return_mana(mana: Mana) -> bool:
	if mana == null:
		push_error("戻すマナが指定されていません。")
		return false
	if not _try_begin_operation():
		return false
	return _battle.get_combatant(actor).return_mana(mana)


## 持ち主のバリアを指定の量に再設定する（得る・削るのではなく置き換える）。修正は乗らず、得たバリアの履歴にも足さない。
func set_barrier(amount: int) -> void:
	if amount < 0:
		push_error("バリアの基礎値が負です：%d" % amount)
		return
	if not _try_begin_operation():
		return
	_battle.get_combatant(actor).set_barrier(amount)


## 持ち主自身のHPを、バリアを無視して減らす（自傷。持ち主の待機効果の修正も、相手の無効化も受けない）。
## 独立のダメージなので直接攻撃にならない。勝敗は適用のたびに判定される。適用した結果を返す。既に勝敗が決まっていれば、すべて0。
func lose_hp(amount: int) -> DamageResult:
	if amount < 0:
		push_error("ダメージの基礎値が負です：%d" % amount)
		return DamageResult.new()
	var context := DamageContext.create(actor, null, DamageOrigin.INDEPENDENT, DamageMitigation.IGNORE_BARRIER)
	if context == null or not _try_begin_operation():
		return DamageResult.new()
	return _battle.apply_damage(actor, amount, context, null)


## 持ち主に付いている別の待機効果（同じ参照）を、別の効果に付け替える。付いていなければエラーにして何もしない。
func replace_other(old_effect: PendingEffect, new_effect: PendingEffect) -> void:
	if old_effect == null or new_effect == null:
		push_error("待機効果が指定されていません。")
		return
	if not _try_begin_operation():
		return
	_battle.get_combatant(actor).replace_pending_effect(old_effect, new_effect)
