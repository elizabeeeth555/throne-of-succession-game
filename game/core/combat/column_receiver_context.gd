class_name ColumnReceiverContext
extends ResolutionContext
## 列の操作（転位・使用済みから戻る・トップから外れる）を受けたカードの、受け手の効果が状態を変えるための操作。有効なのは受け手の解決の間だけ。


## 持ち主がバリアを得る（待機効果の修正を受ける。本体の使用はない）。得た量を返す。既に勝敗が決まっていれば0。
func gain_barrier(amount: int) -> int:
	if amount < 0:
		push_error("バリアの基礎値が負です：%d" % amount)
		return 0
	if not _try_begin_operation():
		return 0
	return _battle.gain_barrier(actor, amount, null)


## このカードをデッキから手札へ戻す（トップから外れた連環）。戻したら true。デッキになければ false。
func return_to_hand(card: Playable) -> bool:
	if not _try_begin_operation():
		return false
	return _battle.column_return_to_hand(actor, card)
