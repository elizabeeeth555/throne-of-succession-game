class_name TraitContext
extends ResolutionContext
## 陣営の特性（CombatantTrait）の誘発で状態を変えるための操作。有効なのは誘発の呼び出しの間だけ。

## この呼び出しで状態を変える操作をしたか（特性が誘発したか）。
var has_operated: bool = false


func _init(p_battle: Battle, p_owner: int) -> void:
	super(p_battle, p_owner)


## 特性の持ち主がバリアを得る。カード・固有行動の本体によらない値なので、次のカードへの修正（基本補助の加算など）は乗らない。
## 得た量はターン内の履歴の合計にも足す。既に勝敗が決まっていれば何もしない。呼び出しが終わった後に呼んだ場合はエラーにして何もしない。
func gain_barrier(amount: int) -> void:
	if amount < 0:
		push_error("バリアの基礎値が負です：%d" % amount)
		return
	if not _try_begin_operation():
		return
	has_operated = true
	_battle.gain_barrier(actor, amount, null)


## 特性の持ち主に待機効果を付ける。同じキーの待機効果が付いていれば付けずに false を返す。既に勝敗が決まっていれば何もしない。
func add_pending_effect(effect: PendingEffect) -> bool:
	if effect == null:
		push_error("待機効果が指定されていません。")
		return false
	if not _try_begin_operation():
		return false
	has_operated = true
	return _battle.try_add_pending_effect(actor, effect)


## 特性の持ち主のバリアを指定の量に再設定する。カード・固有行動の本体によらない値なので、修正は乗らず、得たバリアの履歴にも足さない。
func set_barrier(amount: int) -> void:
	if amount < 0:
		push_error("バリアの基礎値が負です：%d" % amount)
		return
	if not _try_begin_operation():
		return
	has_operated = true
	_battle.get_combatant(actor).set_barrier(amount)
