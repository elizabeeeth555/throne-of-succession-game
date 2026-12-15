class_name RecolorInscriptionEffect
extends InscriptionEffect
## 彩換：次のカードの支払いで、実マナ1個を任意の色として払えるようにする待機効果を付ける（RecolorPending）。


func resolve(context: InscriptionContext) -> void:
	context.add_own_pending_effect(RecolorPending.new())
