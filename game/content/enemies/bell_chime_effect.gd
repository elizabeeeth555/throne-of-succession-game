class_name BellChimeEffect
extends CardEffect
## 灰鐘の司祭の固有行動「鳴鐘」の効果：相手に直接・通常のダメージを与える。解決後に蓄力+1（上限あり）は、司祭の状態（BellRitualPending）が行う。

## 与えるダメージ。
var damage: int


## ダメージが1未満なら push_error して null を返す。
static func create(p_damage: int) -> BellChimeEffect:
	if p_damage < 1:
		push_error("ダメージは1以上です：%d" % p_damage)
		return null
	var effect := BellChimeEffect.new()
	effect.damage = p_damage
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(_usage: Usage, context: EffectContext) -> void:
	context.deal_damage(damage, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
