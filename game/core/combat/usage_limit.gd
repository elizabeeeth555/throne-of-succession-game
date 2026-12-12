class_name UsageLimit
extends RefCounted
## 使えるものの使用制限。

enum {
	## 1個体につき自ターン1回（カード）。
	ONCE_PER_TURN,
	## マナが許す限り、同じ自ターンに何度でも使える（固有行動）。
	REPEATABLE,
}
