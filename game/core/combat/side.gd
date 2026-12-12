class_name Side
extends RefCounted
## 陣営。

enum { HERO, ENEMY }


static func is_defined(value: int) -> bool:
	return value == HERO or value == ENEMY


static func other(side: int) -> int:
	return ENEMY if side == HERO else HERO
