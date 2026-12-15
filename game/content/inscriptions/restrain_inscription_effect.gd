class_name RestrainInscriptionEffect
extends InscriptionEffect
## 牽制：次の敵ターン中、敵の各攻撃ダメージを減らす待機効果を、敵に付ける（RestrainPending）。


func resolve(context: InscriptionContext) -> void:
	context.add_opponent_pending_effect(RestrainPending.new())
