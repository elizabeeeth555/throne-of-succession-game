class_name InscriptionEffect
extends RefCounted
## 刻印の効果。定義と同じく不変で、戦闘中の状態を持たない。状態は InscriptionContext を通してだけ変える。
## 具体的な効果は戦闘の共通土台には置かず、呼び出し側（content・テスト）が派生して実装する。


## 条件を満たしたときに解決する。
func resolve(_context: InscriptionContext) -> void:
	pass
