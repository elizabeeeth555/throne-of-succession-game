class_name Hero
extends RefCounted
## ランの英雄。流派と、表示に使う名前・容姿。容姿は素材を引くためのキーで、性能には影響しない。

var style: int
var name: String
## 容姿（立ち絵などの素材を引くキー）。
var appearance: String


## 引数が英雄として成り立つかを確かめ、成り立たない理由を返す（成り立つなら空文字）。
## 流派は力・護・技のいずれか（共通は英雄の流派ではない）で、名前・容姿は空白だけでない。
static func validate(p_style: int, p_name: String, p_appearance: String) -> String:
	if p_style != CardStyle.POWER and p_style != CardStyle.GUARD and p_style != CardStyle.TECHNIQUE:
		return "英雄の流派は力・護・技のいずれかです：%d" % p_style
	if p_name.strip_edges().is_empty():
		return "英雄の名前が空です。"
	if p_appearance.strip_edges().is_empty():
		return "英雄の容姿が空です。"
	return ""


## 不正なら push_error して null を返す。
static func create(p_style: int, p_name: String, p_appearance: String) -> Hero:
	var error: String = validate(p_style, p_name, p_appearance)
	if error != "":
		push_error(error)
		return null
	var hero := Hero.new()
	hero.style = p_style
	hero.name = p_name
	hero.appearance = p_appearance
	return hero


func equals(other: Hero) -> bool:
	return other != null and style == other.style and name == other.name and appearance == other.appearance
