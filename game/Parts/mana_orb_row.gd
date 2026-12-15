class_name ManaOrbRow
extends HBoxContainer
## 見出し（幅をそろえる）と玉の並び。玉がなければ「—」。玉が多ければ折り返す。見た目は ManaOrbRow.tscn と Theme、ここは玉の数と表示の反映だけ。

## 見出しの文字（シーンで決める）。
@export var title: String = ""

@onready var _title_label: Label = %TitleLabel
@onready var _orbs: Control = %Orbs
@onready var _empty_label: Label = %EmptyLabel


func _ready() -> void:
	_title_label.text = title


## 玉を count 個並べ、i 番目を configure(orb, i) で表示する。0個なら「—」を出す。
func show_orbs(count: int, configure: Callable) -> void:
	ManaOrb.sync(_orbs, count, configure)
	_empty_label.visible = count == 0
