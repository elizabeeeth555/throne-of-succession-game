class_name BarrierCarryPending
extends PendingEffect
## 結界展延の待機効果：持ち主の次の自ターン開始時に、直前の敵ターン終了時の残バリアを持ち越させる。持ち越したらそこで失効するので1回だけ。


func key() -> String:
	return PendingEffectKeys.BARRIER_CARRY


func carries_barrier() -> bool:
	return true
