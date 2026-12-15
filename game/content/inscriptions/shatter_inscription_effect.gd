class_name ShatterInscriptionEffect
extends InscriptionEffect
## 破砕：敵のバリアを最大5取り除く。敵のバリアが0なら、代わりに独立の通常2ダメージを与える。

const BARRIER_LIMIT: int = 5
const DAMAGE: int = 2


func resolve(context: InscriptionContext) -> void:
	if context.opponent_barrier() > 0:
		context.remove_opponent_barrier(BARRIER_LIMIT)
	else:
		context.deal_damage(DAMAGE)
