class_name CardStyle
extends RefCounted
## カードの流派。種類・コストとは独立した分類。保存形式では名前（"Power"など）で書く。

enum { POWER, GUARD, TECHNIQUE, COMMON }

const NAMES: Array[String] = ["Power", "Guard", "Technique", "Common"]


static func is_defined(value: int) -> bool:
	return value >= POWER and value <= COMMON


static func to_name(value: int) -> String:
	return NAMES[value]


static func from_name(text: String) -> int:
	return NAMES.find(text)
