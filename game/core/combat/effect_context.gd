class_name EffectContext
extends ResolutionContext
## カード・固有行動の本体の解決で状態を変えるための操作。有効なのは CardEffect.resolve の間だけ。

var _usage: Usage


func _init(p_battle: Battle, p_usage: Usage) -> void:
	super(p_battle, p_usage.user_side)
	_usage = p_usage


## 使う陣営から相手にダメージを与える。勝敗はダメージを適用するたびに判定される。
## 発生源の軸（直接か独立か）と軽減の軸（通常かバリア無視か）は別々に指定する。
## 本体のダメージは直接で、普通は通常ダメージとしてバリアが先に吸収する。
## 使う陣営の待機効果が、基礎値を修正することがある（PendingEffect.modify_outgoing）。
## 直接ダメージの結果は、使う陣営のターン内の履歴（PlayRecord.body_damage）に記録する。独立のダメージは記録しない。
## piercing は通常ダメージのうち、バリアに吸収されずにHPへ通す最大量。
## 適用した結果を返す。既に勝敗が決まっていて適用しなかった場合は、すべて0。引数が不正・解決が終わった後ならエラーにして、すべて0。
func deal_damage(amount: int, origin: int, mitigation: int, piercing: int = 0) -> DamageResult:
	if amount < 0:
		push_error("ダメージの基礎値が負です：%d" % amount)
		return DamageResult.new()
	var context := DamageContext.create(_usage.user_side, _usage.used, origin, mitigation, piercing)
	if context == null:
		return DamageResult.new()
	if not _try_begin_operation():
		return DamageResult.new()
	return _battle.apply_damage(Side.other(_usage.user_side), amount, context, _usage)


## 使う陣営がバリアを得る。使う陣営の待機効果が、基礎値を修正することがある。
## 得た量はターン内の履歴の合計にも足す。実際に得た量を返す。既に勝敗が決まっていれば何もせず0。
func gain_barrier(amount: int) -> int:
	if amount < 0:
		push_error("バリアの基礎値が負です：%d" % amount)
		return 0
	if not _try_begin_operation():
		return 0
	return _battle.gain_barrier(_usage.user_side, amount, _usage)


## 使う陣営が、自分のバリアを指定の量だけ消費する（結界消費撃）。今のバリアを超えては消費できない（エラーにして何もしない）。
func spend_barrier(amount: int) -> void:
	if not _try_begin_operation():
		return
	_battle.get_combatant(_usage.user_side).spend_barrier(amount)


## 使う陣営が反撃値を得る（迎撃・重迎撃）。
func gain_counter(amount: int) -> void:
	if amount < 0:
		push_error("反撃値が負です：%d" % amount)
		return
	if not _try_begin_operation():
		return
	_battle.get_combatant(_usage.user_side).gain_counter(amount)


## 使う陣営がHPを回復する（最大HPまで）。実際に回復した量を返す。既に勝敗が決まっていれば何もせず0。
func heal_self(amount: int) -> int:
	if amount < 0:
		push_error("回復量が負です：%d" % amount)
		return 0
	if not _try_begin_operation():
		return 0
	return _battle.get_combatant(_usage.user_side).heal(amount)


## 使う陣営が自分のHPを、バリアを無視して減らす（自傷撃）。独立のダメージなので直接攻撃にならない。
## 勝敗は適用のたびに判定される。適用した結果を返す。既に勝敗が決まっていれば、すべて0。
func lose_own_hp(amount: int) -> DamageResult:
	if amount < 0:
		push_error("ダメージの基礎値が負です：%d" % amount)
		return DamageResult.new()
	var context := DamageContext.create(_usage.user_side, null, DamageOrigin.INDEPENDENT, DamageMitigation.IGNORE_BARRIER)
	if context == null or not _try_begin_operation():
		return DamageResult.new()
	return _battle.apply_damage(_usage.user_side, amount, context, null)


## 相手の現在の袋の1個を一様ランダムに破壊する（粉砕）。破壊したら true。破壊できない・既に勝敗が決まっていれば false。
func destroy_opponent_bag_mana() -> bool:
	if not _try_begin_operation():
		return false
	return _battle.destroy_bag_mana(Side.other(_usage.user_side)) >= 0


## 使う陣営に待機効果を付ける。同名の待機効果が残っていて付けられない使用（Usage.can_attach_pending_effect）では付けず、
## それを使用の失敗にはしない（即時効果だけを解決する）。既に勝敗が決まっていれば何もしない。
## 付けたら true。効果が待機効果を宣言していないか、宣言と別のキーの待機効果を付けようとした場合はエラーにして false。
func add_pending_effect(effect: PendingEffect) -> bool:
	if effect == null:
		push_error("待機効果が指定されていません。")
		return false
	# 同名の扱いは宣言したキーで判定するので、宣言と違うキーを付けさせない。
	var declared: CardEffect = _usage.used.effect
	if not declared.declares_pending_effect() or declared.pending_effect_key() != effect.key():
		push_error("待機効果 %s は、この効果が宣言した待機効果ではありません。" % effect.key())
		return false
	if not _try_begin_operation() or not _usage.can_attach_pending_effect:
		return false
	return _battle.try_add_pending_effect(_usage.user_side, effect)


## 使う陣営の今のバリアをすべて消費し、その量を返す（護壁解放）。既に勝敗が決まっていれば何もせず0。
func spend_all_barrier() -> int:
	if not _try_begin_operation():
		return 0
	var user_combatant: Combatant = _battle.get_combatant(_usage.user_side)
	var amount: int = user_combatant.barrier
	user_combatant.spend_barrier(amount)
	return amount


## 相手のマナプールの実マナを、IDで1個破壊する（剥奪）。破壊したら true。
## 既に勝敗が決まっている、またはプールにそのIDがなければ、何もせず false。
func destroy_opponent_pool_mana(mana_id: int) -> bool:
	if not _try_begin_operation():
		return false
	return _battle.get_combatant(Side.other(_usage.user_side)).destroy_pool_mana(mana_id)


## 本体の直接ダメージに続く追加ダメージ（天尽の、削ったバリアの一部のHPへの追加）を、バリアを無視して与える。
## 独立のダメージで、使う陣営の待機効果による修正（倍率・加算）は受けず、本体のダメージの履歴にも記録しない。
## 適用した結果を返す。既に勝敗が決まっていれば、すべて0。
func deal_follow_up_damage(amount: int) -> DamageResult:
	if amount < 0:
		push_error("ダメージの基礎値が負です：%d" % amount)
		return DamageResult.new()
	var context := DamageContext.create(_usage.user_side, _usage.used, DamageOrigin.INDEPENDENT, DamageMitigation.IGNORE_BARRIER)
	if context == null or not _try_begin_operation():
		return DamageResult.new()
	return _battle.apply_damage(Side.other(_usage.user_side), amount, context, null)


## 相手の現在の袋の、爆弾でない1個を一様ランダムに爆弾へ置き換える（爆撃。strong は爆撃＋の強い爆弾）。置き換えたら true。
## 置き換えられない（対象がない・同時保有上限）か、既に勝敗が決まっていれば false。
func place_bomb_in_opponent_bag(strong: bool) -> bool:
	if not _try_begin_operation():
		return false
	return _battle.place_bomb(Side.other(_usage.user_side), strong)


## 自分の現在の袋の、通常色1個を一様ランダムに白へ置き換える（三原色）。persist なら、この戦闘の補充にも維持する。
## 通常色がなく省略したか、既に勝敗が決まっていれば false。
func whiten_own_bag(persist: bool) -> bool:
	if not _try_begin_operation():
		return false
	return _battle.whiten_random(_usage.user_side, persist)


## 自分の現在の袋の、この位置の個体を指定の通常色へ変える（再編）。補充用構成・予約袋の対応する個体も更新する。変えたら true。
func reorganize_own_bag(index: int, color: int) -> bool:
	if not _try_begin_operation():
		return false
	return _battle.reorganize(_usage.user_side, index, color)


## 自分の使えるマナのこのIDの1個を、指定の色へ変える（調律）。変えたら true。
func retune_own_mana(mana_id: int, color: int) -> bool:
	if not _try_begin_operation():
		return false
	return _battle.retune(_usage.user_side, mana_id, color)


## 入替（M4-SIM-002）：自分のデッキ最上と最下を入れ替える。転位したカードの受け手が反応する。既に勝敗が決まっていれば何もしない。
func column_swap_ends() -> void:
	if not _try_begin_operation():
		return
	_battle.column_swap_ends(_usage.user_side)


## 整列（M4-SIM-002）：自分のデッキの上 count 枚を、keys（カードの個体ID。上から）の順に並べ替える。
func column_reorder_top(count: int, keys: Array) -> void:
	if not _try_begin_operation():
		return
	_battle.column_reorder_top(_usage.user_side, count, keys)


## 底送り（M4-SIM-002）：自分の使用済みの1枚（個体ID）をデッキの底へ送る。
func column_send_to_bottom(key: Variant) -> void:
	if not _try_begin_operation():
		return
	_battle.column_send_to_bottom(_usage.user_side, key)


## 再演（M4-SIM-002）：自分の使用済みを全て、使用した順の逆順でデッキトップへ送る。
func column_replay() -> void:
	if not _try_begin_operation():
		return
	_battle.column_replay(_usage.user_side)


## サーチ（M4-SIM-002）：自分のデッキから、このカード（個体ID）を手札へ入れる。
func column_search(keys: Array) -> void:
	if not _try_begin_operation():
		return
	_battle.column_search(_usage.user_side, keys)
