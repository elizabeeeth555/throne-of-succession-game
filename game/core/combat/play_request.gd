class_name PlayRequest
extends RefCounted
## カード・固有行動を使う要求。使うもの・枠ごとの支払いと、固有の選択に分ける。

## 使うもの（手札の個体ID〈int〉、または固有行動のID〈String〉）。
var playable: Variant
## 印字コストの左から右の各枠に割り当てる実マナのID。枠と同じ順に並べる。
var payment: Array[int]
## 固有の選択。型は効果が定義する。選択を受け付けないものでは null。
var choice: Variant


func _init(p_playable: Variant = 0, p_payment: Array[int] = [], p_choice: Variant = null) -> void:
	playable = p_playable
	payment = p_payment
	choice = p_choice
