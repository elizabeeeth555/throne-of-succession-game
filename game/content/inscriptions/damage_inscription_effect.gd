class_name DamageInscriptionEffect
extends InscriptionEffect
## 即時の通常ダメージ（追撃3・猛撃7・初期刻印の力の専用弱効果1）。独立のダメージで、バリアが先に吸収する。

var amount: int


static func create(p_amount: int) -> DamageInscriptionEffect:
	if p_amount <= 0:
		push_error("ダメージは1以上です：%d" % p_amount)
		return null
	var effect := DamageInscriptionEffect.new()
	effect.amount = p_amount
	return effect


func resolve(context: InscriptionContext) -> void:
	context.deal_damage(amount)
