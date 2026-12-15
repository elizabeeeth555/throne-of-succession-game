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
