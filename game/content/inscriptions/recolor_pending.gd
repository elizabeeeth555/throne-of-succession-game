class_name RecolorPending
extends PendingEffect
## 彩換の待機効果：持ち主が次に使うカードの支払いで、実マナ1個を任意の色として払える（白と同じ扱い。元の面・強化・持ち越しの資格は保つ）。
## どの実マナを何色として払うかは、そのカードの支払いの選択で決める（払う色の指定）。使わなくても、次のカード1枚の解決で消費する。
## 持ち主の次の自ターン終了で失効する。


func key() -> String:
	return PendingEffectKeys.INSCRIPTION_RECOLOR


func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_END


func payment_wildcards() -> int:
	return 1


func is_consumed_by(_usage: Usage) -> bool:
	return true
