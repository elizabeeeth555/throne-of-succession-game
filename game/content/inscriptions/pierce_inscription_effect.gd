class_name PierceInscriptionEffect
extends InscriptionEffect
## 穿孔：次の攻撃カードの直接ダメージのうち最大5を貫通させる待機効果を付ける（PiercePending）。


func resolve(context: InscriptionContext) -> void:
	context.add_own_pending_effect(PiercePending.new())
