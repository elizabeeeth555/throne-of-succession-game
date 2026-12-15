class_name TricolorCondition
extends InscriptionCondition
## 三彩：同一ターンに赤・青・黄をすべて払った（実際に払った色で判定する。白は指定した色）。


func is_met(usage: Usage) -> bool:
	var record: TurnRecord = usage.user.turn_record
	return record.has_paid_color(ManaColor.RED) and record.has_paid_color(ManaColor.BLUE) and record.has_paid_color(ManaColor.YELLOW)
