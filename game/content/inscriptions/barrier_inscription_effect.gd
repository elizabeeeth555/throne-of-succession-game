class_name BarrierInscriptionEffect
extends InscriptionEffect
## 即時のバリア（加護3・初期刻印の護の専用弱効果1）。

var amount: int


static func create(p_amount: int) -> BarrierInscriptionEffect:
	if p_amount <= 0:
		push_error("バリアは1以上です：%d" % p_amount)
		return null
	var effect := BarrierInscriptionEffect.new()
	effect.amount = p_amount
	return effect


func resolve(context: InscriptionContext) -> void:
	context.gain_barrier(amount)
