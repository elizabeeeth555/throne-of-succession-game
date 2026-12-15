class_name RefluxInscriptionEffect
extends InscriptionEffect
## 還流：次のカードの支払いに実際に使った実マナ1個を選んで返却する待機効果を付ける（RefluxPending）。


func resolve(context: InscriptionContext) -> void:
	context.add_own_pending_effect(RefluxPending.new())
