class_name SootBladeSentryStrategy
extends EnemyStrategy
## 煤刃の衛兵の行動の選び方：合法な行動があれば必ず使う。
## 合法な行動が複数あれば、固有行動の並び順で先のものを、合法な支払いの列挙（PaymentOptions）の先頭の支払いで使う。合法な行動がなければ無理に行動しない。


func choose_next_play(battle: Battle) -> PlayRequest:
	if battle.is_over():
		return null
	for playable in battle.active.playables:
		var options: Array[PaymentOption] = PaymentOptions.options_for(battle, playable.key)
		if not options.is_empty():
			return PlayRequest.new(playable.key, options[0].payment)
	return null


## 衛兵のプール上限は0なので、何も保存しない。
func choose_pool_saves(_battle: Battle) -> Array[int]:
	var none: Array[int] = []
	return none
