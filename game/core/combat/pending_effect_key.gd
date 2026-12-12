class_name PendingEffectKey
extends RefCounted
## 待機効果の識別キー（同名の待機効果の「名前」）。カードIDから機械的には作らず、効果ごとに手で付ける（例：basic_support）。
## 書式は CardId と同じ。値は String で持ち、空文字は「未指定」。

static func is_valid(value: String) -> bool:
	return IdFormat.is_snake_case(value)
