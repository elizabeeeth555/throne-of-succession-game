class_name ChoiceState
extends RefCounted
## 画面共通の選択強調・解除・無効状態（M4-UI-002）。候補カード・流派・工房の選択肢など、選んで確定する項目はすべてここで見た目を揃える。
## - 選択中：金枠（型バリエーション SelectedCandidateCard）と✓。
## - 未選択：CandidateCard。解除（同じ項目の再クリック）は、各画面が選択を外してから apply し直す。
## - 押せない：未選択のときだけ全体を減光する。濃さは Theme の CandidateCard/constants/disabled_alpha_percent。
##   選択中のまま押せない（確定済みの選択。例：カード獲得で選んだ流派）は減光せず金枠のまま。
## 見た目の値（枠・色・✓の位置・減光の濃さ）は Theme と部品 TickBadge.tscn にあり、ここは状態の切り替えだけ。

const NORMAL: StringName = &"CandidateCard"
const SELECTED: StringName = &"SelectedCandidateCard"
const _TICK_SCENE: String = "res://Parts/TickBadge.tscn"
const _TICK_NAME: String = "TickBadge"
const _DIM_CONSTANT: StringName = &"disabled_alpha_percent"


## button を選択状態 selected・押せるか enabled に揃える。tick が真なら選択中に✓を出す。
## ✓は button の中の TickBadge という名前のノードを使い、無ければ（選択中になった初回だけ）共通部品 TickBadge.tscn を足す。
static func apply(button: Button, selected: bool, enabled: bool = true, tick: bool = true) -> void:
	button.theme_type_variation = SELECTED if selected else NORMAL
	button.disabled = not enabled
	var badge := _tick_badge(button, tick and selected)
	if badge != null:
		badge.visible = tick and selected
	dim(button, not enabled and not selected)


## control を無効の減光にするか（候補カード以外の選択肢、例：マナの玉の選択肢にも使う）。
static func dim(control: Control, dimmed: bool) -> void:
	var alpha: float = control.get_theme_constant(_DIM_CONSTANT, NORMAL) / 100.0
	control.modulate.a = alpha if dimmed else 1.0


## 減光中か（テスト・確認用）。
static func is_dimmed(control: Control) -> bool:
	return control.modulate.a < 1.0


static func _tick_badge(button: Button, create: bool) -> Control:
	var badge := button.find_child(_TICK_NAME, true, false) as Control
	if badge == null and create:
		badge = (load(_TICK_SCENE) as PackedScene).instantiate() as Control
		badge.name = _TICK_NAME
		button.add_child(badge)
	return badge
