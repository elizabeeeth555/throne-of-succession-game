class_name ChainSlashCondition
extends InscriptionCondition
## 連斬：名前が異なる攻撃カード2枚の直接ダメージで、それぞれ敵のHPまたはバリアを1以上減らした。
## 数えるのはカード本体の直接ダメージだけ（強化マナ・刻印の独立ダメージは数えない）。同じカードの別個体・その強化版は同じ名前として扱う。


func is_met(usage: Usage) -> bool:
	var names: Dictionary = {}
	for play in usage.user.turn_record.plays:
		if play.used.kind != CardKind.ATTACK:
			continue
		var reduced: int = 0
		for result in play.body_damage:
			reduced += result.barrier_damage + result.hp_damage
		if reduced >= 1:
			names[_name_of(play.used)] = true
	return names.size() >= 2


# カードの名前（強化の有無・個体によらない定義のID）。カード以外は使うものの識別値。
static func _name_of(used: Playable) -> String:
	if used is CardInstance:
		return (used as CardInstance).definition.id
	return str(used.key)
