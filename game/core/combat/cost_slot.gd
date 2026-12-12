class_name CostSlot
extends RefCounted
## カードに印字されたコストの1枠。色枠は同色の実マナ1個、任意枠はどの色の実マナでも1個で満たす。

enum { RED, BLUE, YELLOW, ANY }


static func is_defined(value: int) -> bool:
	return value >= RED and value <= ANY
