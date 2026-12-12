class_name EnemyId
extends RefCounted
## 敵1種類のID。表示名とは別の不変の値で、固有行動のID（EnemyActionId）の前半にも使う（例：soot_blade_sentry）。
## 書式は CardId と同じ。値は String で持ち、空文字は「未指定」。

static func is_valid(value: String) -> bool:
	return IdFormat.is_snake_case(value)
