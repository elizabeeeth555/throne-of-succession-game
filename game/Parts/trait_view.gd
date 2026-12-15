class_name TraitView
extends VBoxContainer
## 敵の特性1つ（名前・説明・今の状態）。状態は出せるときだけ出す。見た目は TraitView.tscn と Theme、ここは表示内容の反映だけ。

const SCENE_PATH: String = "res://Parts/TraitView.tscn"

@onready var _name_label: Label = %NameLabel
@onready var _body_label: Label = %BodyLabel
@onready var _state_label: Label = %StateLabel


static func create() -> TraitView:
	return (load(SCENE_PATH) as PackedScene).instantiate() as TraitView


## state は今の状態の文（null なら出さない）。
func show_trait(trait_instance: CombatantTrait, state: Variant) -> void:
	_name_label.text = "特性「%s」" % TraitText.name_of(trait_instance)
	_body_label.text = TraitText.describe(trait_instance)
	_state_label.visible = state != null
	if state != null:
		_state_label.text = "状態：%s" % state
