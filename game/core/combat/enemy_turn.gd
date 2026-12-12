class_name EnemyTurn
extends RefCounted
## 敵の手番を1手ずつ進める。1手は「使う」か「自ターンを終える」のどちらか。
## 画面は1手ごとに間を置いて表示できる。

## 1自ターンに使える回数の上限。選び方の誤りで終わらなくなるのを防ぐ。
const MAX_PLAYS_PER_TURN: int = 32


## 敵の手番を1手進める。決着後や敵の手番でないとき、上限に達したのに使おうとしたとき、選んだ手が使えないときは、
## 何も変えずに FAILED で理由を返す。
static func step(battle: Battle, strategy: EnemyStrategy) -> EnemyStepResult:
	if battle.is_over():
		return EnemyStepResult.new(EnemyStepResult.FAILED, null, "戦闘は決着しています。")
	if battle.active_side != Side.ENEMY:
		return EnemyStepResult.new(EnemyStepResult.FAILED, null, "敵の手番ではありません。")

	var request: PlayRequest = strategy.choose_next_play(battle)
	if request == null:
		var error: String = battle.end_turn(strategy.choose_pool_saves(battle))
		if error != "":
			return EnemyStepResult.new(EnemyStepResult.FAILED, null, error)
		return EnemyStepResult.new(EnemyStepResult.TURN_ENDED)

	# 上限に達したら、黙って自ターンを終えずに失敗にする（選び方の誤りを握りつぶさない）。
	var plays: Array[PlayRecord] = battle.enemy.turn_record.plays
	if plays.size() >= MAX_PLAYS_PER_TURN:
		return EnemyStepResult.new(EnemyStepResult.FAILED, null, "敵が同じ自ターンに%d回を超えて使おうとしました。" % MAX_PLAYS_PER_TURN)

	var outcome: PlayOutcome = battle.play(request)
	if not outcome.is_ok():
		return EnemyStepResult.new(EnemyStepResult.FAILED, null, outcome.error)
	# plays は取得時点の読み取り専用コピーなので、使った後の履歴を取り直して末尾を返す。
	var after: Array[PlayRecord] = battle.enemy.turn_record.plays
	return EnemyStepResult.new(EnemyStepResult.PLAYED, after[after.size() - 1])
