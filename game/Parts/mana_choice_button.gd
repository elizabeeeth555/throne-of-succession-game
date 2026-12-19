class_name ManaChoiceButton
extends Button
## 選択肢になる実マナ1個のボタン（玉1つ。選んでいれば金枠＋チェック）。見た目は ManaChoiceButton.tscn、ここは玉の表示だけ。

const SCENE_PATH: String = "res://Parts/ManaChoiceButton.tscn"
const _ORB_DIAMETER: float = 30.0

@onready var _orb: ManaOrb = %Orb


static func create() -> ManaChoiceButton:
	return (load(SCENE_PATH) as PackedScene).instantiate() as ManaChoiceButton


## mana の玉を出す。selected なら選んでいる表示にする。
func show_mana(mana: Mana, selected: bool) -> void:
	tooltip_text = GameText.mana(mana)
	_orb.show_mana(mana, _ORB_DIAMETER, selected)


## 支払いの選択肢の、実マナの種類（色・持越・強化・払う色）の玉を出す。selected なら選んでいる表示にする。
func show_kind(kind: ManaKind, selected: bool) -> void:
	tooltip_text = GameText.mana_kind(kind)
	_orb.show_kind(kind, _ORB_DIAMETER, selected)


## 恒久袋のマナ1個の玉を出す（マナ工房）。selected なら選んでいる表示、強化済みなど選べないときは disabled にし、画面共通の無効の減光（ChoiceState）にする。
func show_permanent(mana: PermanentMana, selected: bool, can_choose: bool) -> void:
	tooltip_text = GameText.token(mana.token())
	disabled = not can_choose
	ChoiceState.dim(self, not can_choose and not selected)
	_orb.show_token(mana.token(), _ORB_DIAMETER, selected)
	_orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
