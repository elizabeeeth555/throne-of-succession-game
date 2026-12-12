class_name CardKind
extends RefCounted
## カード・固有行動の種類。使用時の分岐や実際に与えた効果によらず、カード・固有行動ごとに固定。

enum { ATTACK, DEFENSE, SUPPORT }


static func is_defined(value: int) -> bool:
	return value >= ATTACK and value <= SUPPORT
