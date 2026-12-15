class_name MapNodeButton
extends Button
## マップのマス1つ（番号と種類の文字、状態ごとの見た目、エリートの敵名、現在地の表示）。見た目と配置は MapNodeButton.tscn と Theme（型バリエーション MapNodeButton〜）、
## ここは表示内容と状態の反映だけ。押せるのは今選べるマス（CHOICE）だけで、押された通知は Button の pressed をそのまま使う。

const SCENE_PATH: String = "res://Parts/MapNodeButton.tscn"

## マスの見た目の状態。
enum State {
	## 通過したマス（現在地を除く）。
	VISITED,
	## 現在地。
	CURRENT,
	## 今選べる次のマス。
	CHOICE,
	## 選ばなかった枝のマスなど、もう入れないマス。
	CLOSED,
	## この先で入れるマス。
	AHEAD,
}

const _VARIATIONS: Dictionary = {
	State.VISITED: &"MapNodeButtonVisited",
	State.CURRENT: &"MapNodeButtonCurrent",
	State.CHOICE: &"MapNodeButtonChoice",
	State.CLOSED: &"MapNodeButtonClosed",
	State.AHEAD: &"MapNodeButtonAhead",
}

var _node: MapNode = null
var _state: int = State.AHEAD

@onready var _elite_name_label: Label = %EliteNameLabel
@onready var _here_label: Label = %HereLabel


static func create(node: MapNode, state: int) -> MapNodeButton:
	var button := (load(SCENE_PATH) as PackedScene).instantiate() as MapNodeButton
	button._node = node
	button._state = state
	return button


func _ready() -> void:
	text = node_text(_node)
	theme_type_variation = _VARIATIONS[_state]
	disabled = _state != State.CHOICE
	_here_label.visible = _state == State.CURRENT

	# エリートの敵は入場前に確認できる（M4-MAP-001・M4-ENEMY-002）。
	if _node.kind == MapNodeKind.ELITE_BATTLE and not _node.enemy.is_empty():
		_elite_name_label.text = EnemyRoster.name_of(_node.enemy)
		_elite_name_label.theme_type_variation = &"MapEliteNameLabelClosed" if _state == State.CLOSED else &"MapEliteNameLabel"
		_elite_name_label.visible = true


## マスに書く文字：番号と種類（王戦は「王戦」だけ）。
static func node_text(node: MapNode) -> String:
	if node.id.row > RunMap.LAST_ROW:
		return GameText.row(node.id.row)
	return "%s\n%s" % [GameText.row(node.id.row), GameText.node_kind(node.kind)]
