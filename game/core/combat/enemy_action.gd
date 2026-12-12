class_name EnemyAction
extends Playable
## 敵の固有行動。カードと同じ効果の仕組みで扱い、マナが許す限り同じ自ターンに何度でも使える。

var id: String


## 引数が不正なら push_error して null を返す。
static func create(p_id: String, p_kind: int, p_cost: Array[int], p_effect: CardEffect) -> EnemyAction:
	if not EnemyActionId.is_valid(p_id):
		push_error("固有行動のIDが指定されていないか、書式が正しくありません：%s" % p_id)
		return null
	if not CardKind.is_defined(p_kind):
		push_error("種類が範囲外です。")
		return null
	if p_effect == null:
		push_error("効果が指定されていません。")
		return null
	var action := EnemyAction.new()
	action.id = p_id
	action.key = p_id
	action.kind = p_kind
	action.cost = p_cost.duplicate()
	action.cost.make_read_only()
	action.effect = p_effect
	action.is_upgraded = false
	action.usage_limit = UsageLimit.REPEATABLE
	return action
