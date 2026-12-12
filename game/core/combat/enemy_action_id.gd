class_name EnemyActionId
extends RefCounted
## 敵の固有行動のID。敵のIDと行動の名前を . でつないだ形（例：soot_blade_sentry.strike）。値は String で持つ。
## 両側とも CardId と同じ書式。

static var _format: RegEx = IdFormat.compile("^[a-z][a-z0-9]*(?:_[a-z0-9]+)*\\.[a-z][a-z0-9]*(?:_[a-z0-9]+)*$")


static func is_valid(value: String) -> bool:
	return IdFormat.full_match(_format, value)


## この固有行動が、その敵のものか（IDの前半が敵のIDと同じか）。
static func belongs_to(action_id: String, enemy_id: String) -> bool:
	return action_id != "" and enemy_id != "" and action_id.begins_with(enemy_id + ".")
