class_name EnemyStrategy
extends RefCounted
## 敵の行動の選び方。戦闘の共通の状態遷移（Battle）に対して、手番の敵が次に何をするかだけを決める。
## 状態は変えない。決めた手は Battle.play と同じ要求で返し、合法性は共通の判定が確かめる。


## 次に使うものと支払い。もう使わずに自ターンを終えるなら null。
func choose_next_play(_battle: Battle) -> PlayRequest:
	return null


## 自ターンを終えるときにマナプールへ保存するマナのID。
func choose_pool_saves(_battle: Battle) -> Array[int]:
	return []
