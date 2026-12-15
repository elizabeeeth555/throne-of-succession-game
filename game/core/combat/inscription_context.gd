class_name InscriptionContext
extends ResolutionContext
## 刻印の効果の解決で状態を変えるための操作。有効なのは InscriptionEffect.resolve の間だけ。
## 刻印の値はカード・固有行動の本体によらない独立の値なので、次のカードへの修正（基本補助の加算など）は乗らず、直接攻撃にもならない。


func _init(p_battle: Battle, p_owner: int) -> void:
	super(p_battle, p_owner)


## 持ち主から相手へ、独立の通常ダメージを与える（バリアが先に吸収する）。勝敗は適用のたびに判定される。
## 適用した結果を返す。既に勝敗が決まっていれば、すべて0。
func deal_damage(amount: int) -> DamageResult:
	if amount < 0:
		push_error("ダメージの基礎値が負です：%d" % amount)
		return DamageResult.new()
	var context := DamageContext.create(actor, null, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)
	if context == null or not _try_begin_operation():
		return DamageResult.new()
	return _battle.apply_damage(Side.other(actor), amount, context, null)


## 持ち主がバリアを得る。得た量はターン内の履歴の合計にも足す。
func gain_barrier(amount: int) -> void:
	if amount < 0:
		push_error("バリアの基礎値が負です：%d" % amount)
		return
	if not _try_begin_operation():
		return
	_battle.gain_barrier(actor, amount, null)


## 相手のバリアを最大 limit まで取り除く（ダメージではない）。取り除いた量を返す。
func remove_opponent_barrier(limit: int) -> int:
	if limit < 0:
		push_error("取り除く量が負です：%d" % limit)
		return 0
	if not _try_begin_operation():
		return 0
	var opponent_combatant: Combatant = _battle.get_combatant(Side.other(actor))
	var removed: int = mini(limit, opponent_combatant.barrier)
	opponent_combatant.spend_barrier(removed)
	return removed


## 相手のバリア。
func opponent_barrier() -> int:
	return _battle.get_combatant(Side.other(actor)).barrier


## 持ち主に待機効果を付ける（この使用で付くので、この使用自身には反応しない＝「次のカード」）。同じキーが付いていれば付けずに false。
func add_own_pending_effect(effect: PendingEffect) -> bool:
	if effect == null:
		push_error("待機効果が指定されていません。")
		return false
	if not _try_begin_operation():
		return false
	return _battle.try_add_pending_effect(actor, effect)


## 相手に待機効果を付ける（相手が出す値の修正など）。同じキーが付いていれば付けずに false。
func add_opponent_pending_effect(effect: PendingEffect) -> bool:
	if effect == null:
		push_error("待機効果が指定されていません。")
		return false
	if not _try_begin_operation():
		return false
	return _battle.try_add_pending_effect(Side.other(actor), effect)
