class_name ManaColor
extends RefCounted
## 実マナの色。赤＝攻撃、青＝防御、黄＝特殊。保存形式では名前（"Red"など）で書く。

enum { RED, BLUE, YELLOW }

const NAMES: Array[String] = ["Red", "Blue", "Yellow"]


static func is_defined(value: int) -> bool:
	return value >= RED and value <= YELLOW


static func to_name(value: int) -> String:
	return NAMES[value]


## 名前から値へ。知らない名前なら -1。
static func from_name(text: String) -> int:
	return NAMES.find(text)
