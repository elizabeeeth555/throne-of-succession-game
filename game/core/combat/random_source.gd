class_name RandomSource
extends RefCounted
## 乱数の受け口。戦闘・ラン生成は乱数を外から渡され、この型のメソッドだけを使う。
## テストで引く値を固定できるよう、派生（DeterministicRandom・テスト用の台本つき乱数）に差し替えられる。


## 0以上 max_value 未満の整数。
func next_below(_max_value: int) -> int:
	push_error("RandomSource.next_below が実装されていません。")
	return 0


## min_value 以上 max_value 未満の整数。
func next_between(_min_value: int, _max_value: int) -> int:
	push_error("RandomSource.next_between が実装されていません。")
	return 0


## 0以上 long.MaxValue 未満の整数。
func next_int64() -> int:
	push_error("RandomSource.next_int64 が実装されていません。")
	return 0
