class_name InscriptionCondition
extends RefCounted
## 刻印の発動条件。定義と同じく不変で、戦闘中の状態を持たない。判定は、カード・固有行動を解決し終えた後に、
## 使った陣営のターン内の履歴（TurnRecord。今の使用の記録を含む）から行う。
## 具体的な条件は戦闘の共通土台には置かず、呼び出し側（content・テスト）が派生して実装する。


## 今の使用を解決し終えた時点で、条件を満たしているか。状態は変えない。
func is_met(_usage: Usage) -> bool:
	return false
