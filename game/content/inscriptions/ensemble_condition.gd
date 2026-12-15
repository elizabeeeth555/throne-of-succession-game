class_name EnsembleCondition
extends InscriptionCondition
## 連奏：同一ターンに3カードを使用した。


func is_met(usage: Usage) -> bool:
	return usage.user.turn_record.plays.size() >= 3
