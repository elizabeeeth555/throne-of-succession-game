class_name PriorityActionStrategy
extends EnemyStrategy
## 衛兵以外の通常敵（呪術師・守衛・処刑人）の行動の選び方。SPECは衛兵以外の方針を定めないので、衛兵と同じ最小の作法にそろえる：
## 合法な行動があれば、固有行動の並び順で先のものを、合法な支払いの列挙（PaymentOptions）の先頭の支払いで使う。
## 敵の定義は消費の大きい行動を先に並べるので、組み合わせの行動（例：赤黄）が単色の行動より先に選ばれる。
## 合法な行動がなければ無理に行動せず、使わなかった当ターン抽選分をプール上限まで保存する（保存資格のない持ち越し分は保存しない）。
## 行動が選択（相手のプールの破壊）を求めるときは、選択肢（相手のプールの個体）の先頭を選ぶ。
##
## hold_color は、プールの空きがあるとき、使えるマナがその色の当ターン抽選分1個だけなら使わず保存する色（色なし＝-1）。
## 呪術師の赤黄は、袋の抽選が1個でプール上限が1なので、黄を保存して次の赤と合わせないと使えない。

var _hold_color: int


func _init(p_hold_color: int = -1) -> void:
	_hold_color = p_hold_color


func choose_next_play(battle: Battle) -> PlayRequest:
	if battle.is_over() or _should_hold(battle):
		return null
	for playable in battle.active.playables:
		var options: Array[PaymentOption] = PaymentOptions.options_for(battle, playable.key)
		if options.is_empty():
			continue
		var request := PlayRequest.new(playable.key, options[0].payment)
		for prompt in battle.choice_prompts(request):
			prompt.apply_to(request, prompt.options[0].id)
		return request
	return null


func choose_pool_saves(battle: Battle) -> Array[int]:
	var saves: Array[int] = []
	if battle.is_over():
		return saves
	for mana in battle.active.available_mana:
		if saves.size() >= battle.active.max_pool_size:
			break
		if not mana.is_carried:
			saves.append(mana.id)
	return saves


func _should_hold(battle: Battle) -> bool:
	if _hold_color < 0 or battle.active.max_pool_size < 1:
		return false
	var available: Array[Mana] = battle.active.available_mana
	return available.size() == 1 and not available[0].is_carried and available[0].color == _hold_color
