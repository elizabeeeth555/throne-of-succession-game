class_name ManaColor
extends RefCounted
## 実マナの色。赤＝攻撃、青＝防御、黄＝特殊。保存形式では名前（"Red"など）で書く。
## 白（WHITE）は三原色が作る特殊なマナの面で、赤・青・黄のどの1色としても払える。保存するランの袋・刻印の色には使わない
## （NAMES・is_defined は赤・青・黄だけ）。

enum { RED, BLUE, YELLOW, WHITE }

const NAMES: Array[String] = ["Red", "Blue", "Yellow"]

## 爆弾の面（BagToken）。袋の個体にだけあり、実マナの面にはならない（is_face・is_defined は false）。
const BOMB: int = 4


## 赤・青・黄のどれかか（ランの袋・刻印の色として成り立つ値）。
static func is_defined(value: int) -> bool:
	return value >= RED and value <= YELLOW


## 実マナの面として成り立つか（赤・青・黄・白）。
static func is_face(value: int) -> bool:
	return value >= RED and value <= WHITE


static func to_name(value: int) -> String:
	if value == WHITE:
		return "White"
	return "Bomb" if value == BOMB else NAMES[value]


## 名前から値へ。知らない名前なら -1。
static func from_name(text: String) -> int:
	return NAMES.find(text)
