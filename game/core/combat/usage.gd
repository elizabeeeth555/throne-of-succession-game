class_name Usage
extends RefCounted
## 1回の使用（カード・固有行動）の内容。合法性の判定と解決の両方に渡す。
## 使う陣営は user_side だけで表し、陣営の状態（user・opponent）はここから引く。

var _battle: Battle

## 使う陣営（手番の陣営）。
var user_side: int
## 使うもの（カードの個体・固有行動）。
var used: Playable
## 支払う実マナ（印字コストの左から右の順）。
var paid: Array[Mana]
## 固有の選択。なければ null。
var choice: Variant
## 効果が提示した候補。選択はこの中から選ぶ。候補を出さないものでは空。
var candidates: Array = []
## 本体の解決で待機効果を付けられるか。同名の待機効果が残っている間は false で、即時効果だけを解決する。
## 合法性の判定（PlayLegality）が、効果の宣言と使う陣営の待機効果から決める。
var can_attach_pending_effect: bool = true
## 支払う実マナごとに、実際に払った色（赤・青・黄。paid と同じ並び）。白マナは指定した1色、白以外は自分の色。
## 追加の支払い分は面そのもの（白なら白）。履歴・分岐・点火の返却・刻印は、実際に払った色で判定する。
var paid_colors: Array[int] = []
## 印字コストに加えて追加で支払った実マナの個数（paid の末尾のこの個数が追加分）。
var extra_paid_count: int = 0
## 使う陣営の待機効果が求める選択（待機効果のキー → 選んだ実マナのID）。
var pending_choices: Dictionary = {}
## マナの代わりに代償（SubstitutePayment）で払った枠の数と、その方式（払っていなければ 0・NONE）。paid にはその枠のマナは入らない。
var substituted_slots: int = 0
var substitute_kind: int = SubstitutePayment.NONE
## この使用の支払いで色数条件（M4-SIM-002）が数える色（赤・青・黄。重複可）。
## 固定色の枠はその色（常に数える）、任意の枠は払った色、踏み倒し（コスト0）と白マナ払い・任意枠の代償払いは数えない。
var counted_colors: Array[int] = []


func _init(p_battle: Battle, p_user_side: int, p_used: Playable, p_paid: Array[Mana], p_choice: Variant) -> void:
	_battle = p_battle
	user_side = p_user_side
	used = p_used
	paid = p_paid
	choice = p_choice


## 使う陣営の状態。
var user: Combatant:
	get:
		return _battle.get_combatant(user_side)

## 相手の陣営の状態。
var opponent: Combatant:
	get:
		return _battle.get_combatant(Side.other(user_side))


## 提示と同じ内容の別の使用（候補だけ差し替える）。
func with_candidates(p_candidates: Array) -> Usage:
	var copy := Usage.new(_battle, user_side, used, paid, choice)
	copy.candidates = p_candidates
	copy.paid_colors = paid_colors
	copy.can_attach_pending_effect = can_attach_pending_effect
	copy.extra_paid_count = extra_paid_count
	copy.pending_choices = pending_choices
	copy.substituted_slots = substituted_slots
	copy.substitute_kind = substitute_kind
	copy.counted_colors = counted_colors
	return copy
