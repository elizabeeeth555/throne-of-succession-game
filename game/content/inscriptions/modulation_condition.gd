class_name ModulationCondition
extends InscriptionCondition
## 転調：同一ターンに連続した2カードの支払い色集合が重ならない（直前の使用と今の使用を比べる。実際に払った色で判定する）。


func is_met(usage: Usage) -> bool:
	var plays: Array[PlayRecord] = usage.user.turn_record.plays
	if plays.size() < 2:
		return false
	var previous: Array[int] = plays[plays.size() - 2].paid_colors
	var current: Array[int] = plays[plays.size() - 1].paid_colors
	if previous.is_empty() or current.is_empty():
		return false
	for color in current:
		if previous.has(color):
			return false
	return true
