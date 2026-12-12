class_name RandomState
extends RefCounted
## DeterministicRandom の内部状態。この値から戻すと、取り出した時点と同じ並びの乱数を返す。
## 64ビットは符号付き整数のビット列として持つ（GDScriptに符号なし64ビットがないため）。保存形式では符号なしの10進で書く。
## 4つすべてが0の状態はアルゴリズム上ありえない（0しか返さなくなる）ので受け付けない。

var s0: int
var s1: int
var s2: int
var s3: int


func _init(p_s0: int = 0, p_s1: int = 0, p_s2: int = 0, p_s3: int = 0) -> void:
	s0 = p_s0
	s1 = p_s1
	s2 = p_s2
	s3 = p_s3


func is_valid() -> bool:
	return (s0 | s1 | s2 | s3) != 0


func equals(other: RandomState) -> bool:
	return other != null and s0 == other.s0 and s1 == other.s1 and s2 == other.s2 and s3 == other.s3
