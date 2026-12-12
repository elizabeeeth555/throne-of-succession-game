class_name CardInstance
extends Playable
## 所持するカード1枚（個体）。数値は持たず、効果が定義のパラメータと「強化済みか」から解決時に引く。強化は個体ごとに1回。
## 戦闘では、1個体につき自ターン1回だけ使える。

## 強化済みの個体の名前に付ける記号。
const UPGRADE_MARK: String = "＋"

var id: int
var definition: CardDefinition
## 表示名。強化済みなら記号を付ける。
var name: String
var style: int


func _init(p_id: int, p_definition: CardDefinition, p_is_upgraded: bool = false) -> void:
	assert(p_definition != null, "カード定義が必要です。")
	id = p_id
	definition = p_definition
	key = p_id
	is_upgraded = p_is_upgraded
	name = p_definition.name + UPGRADE_MARK if p_is_upgraded else p_definition.name
	kind = p_definition.kind
	style = p_definition.style
	cost = p_definition.cost
	effect = p_definition.effect
	usage_limit = UsageLimit.ONCE_PER_TURN
