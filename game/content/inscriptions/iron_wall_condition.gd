class_name IronWallCondition
extends InscriptionCondition
## 鉄壁：自ターン中に得たバリアの合計が基準以上（カード本体・強化マナなど発生源を問わず、ターン内の履歴の合計）。

const THRESHOLD: int = 8


func is_met(usage: Usage) -> bool:
	return usage.user.turn_record.barrier_gained >= THRESHOLD
