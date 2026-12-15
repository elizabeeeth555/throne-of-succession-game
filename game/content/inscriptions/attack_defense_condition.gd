class_name AttackDefenseCondition
extends InscriptionCondition
## 攻守：同一ターンに攻撃カードと防御カードの両方を使用した（カードの種類は固定。実際のダメージ・バリアの有無は問わない）。


func is_met(usage: Usage) -> bool:
	var attacked: bool = false
	var defended: bool = false
	for play in usage.user.turn_record.plays:
		attacked = attacked or play.used.kind == CardKind.ATTACK
		defended = defended or play.used.kind == CardKind.DEFENSE
	return attacked and defended
