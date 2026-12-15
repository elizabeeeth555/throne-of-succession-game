class_name EnemyPlayableView
extends PanelContainer
## 敵の公開カード・行動1つ（コストの玉＋名前と効果の文）。王の手札のカードは名前を添え、固有行動は効果の文だけを出す。
## 見た目と配置は EnemyPlayableView.tscn と Theme、ここは表示内容と使用済みの暗さの反映だけ。

const SCENE_PATH: String = "res://Parts/EnemyPlayableView.tscn"
## 使用済みの暗さ（敵の手番の間だけ）。値はシーンで決める。
@export_range(0.0, 1.0) var used_alpha: float = 0.4
const _COST_ORB_DIAMETER: float = 15.0

@onready var _name_label: Label = %NameLabel
@onready var _description_label: Label = %DescriptionLabel
@onready var _cost_orbs: Control = %CostOrbs


static func create() -> EnemyPlayableView:
	return (load(SCENE_PATH) as PackedScene).instantiate() as EnemyPlayableView


## is_used_dimmed は使用済みとして暗くするか。
func show_playable(playable: Playable, is_used_dimmed: bool) -> void:
	modulate.a = used_alpha if is_used_dimmed else 1.0
	if playable is CardInstance:
		var card := playable as CardInstance
		_name_label.text = card.name
		_description_label.text = PlayableText.describe(card)
		_description_label.visible = true
	else:
		_name_label.text = PlayableText.describe(playable)
		_description_label.visible = false

	ManaOrb.sync(_cost_orbs, playable.cost.size(), func(orb: ManaOrb, i: int) -> void: orb.show_slot(playable.cost[i], _COST_ORB_DIAMETER))
