class_name ManaEnhancement
extends RefCounted
## マナ1個に付く強化の種類（M4-BAT-003）。1個に1種類まで。支払い時に、攻撃強化は通常4ダメージ、防御強化はバリア4を解決する。
## 元の属性（色）は変えない。抽選・保存だけでは発動せず、返却後に再び支払えばまた発動する。保存形式では名前（"Attack"など）で書く。

enum { NONE, ATTACK, DEFENSE }

const NAMES: Array[String] = ["None", "Attack", "Defense"]

## 攻撃強化の支払い時ダメージ。
const ATTACK_DAMAGE: int = 4
## 防御強化の支払い時バリア。
const DEFENSE_BARRIER: int = 4


static func is_defined(value: int) -> bool:
	return value >= NONE and value <= DEFENSE


static func to_name(value: int) -> String:
	return NAMES[value]


## 名前から値へ。知らない名前なら -1。
static func from_name(text: String) -> int:
	return NAMES.find(text)
