class_name PlayRequest
extends RefCounted
## カード・固有行動を使う要求。使うもの・枠ごとの支払いと、固有の選択に分ける。

## 使うもの（手札の個体ID〈int〉、または固有行動のID〈String〉）。
var playable: Variant
## 印字コストの左から右の各枠に割り当てる実マナのID。枠と同じ順に並べる。
## 効果が代償（CardEffect.substitute_payment）を認めるカードは、枠のマナの代わりに SubstitutePayment.BARRIER_ID・LIFE_ID を入れて、バリア・ライフで払える。
var payment: Array[int]
## 固有の選択。型は効果が定義する。選択を受け付けないものでは null。
var choice: Variant
## 印字コストに加えて追加で支払う実マナのID（CardEffect.allows_extra_payment のカードだけ。任意の色・個数）。
var extra_payment: Array[int]
## 使う陣営の待機効果が求める選択（待機効果のキー → 選んだ実マナのID。PendingEffect.choice_prompt）。
var pending_choices: Dictionary
## 印字コストの左から右の各枠で、払う色（ManaColor の赤・青・黄）。白マナを任意枠で払うときだけ指定が要る
## （白以外は自分の色、白で色枠を払うときはその枠の色が決まる）。空なら省略（上の決まり方だけで足りるときの既定）。
var payment_colors: Array[int]


func _init(p_playable: Variant = 0, p_payment: Array[int] = [], p_choice: Variant = null, p_extra_payment: Array[int] = [], p_pending_choices: Dictionary = {}, p_payment_colors: Array[int] = []) -> void:
	playable = p_playable
	payment = p_payment
	choice = p_choice
	extra_payment = p_extra_payment
	pending_choices = p_pending_choices
	payment_colors = p_payment_colors
