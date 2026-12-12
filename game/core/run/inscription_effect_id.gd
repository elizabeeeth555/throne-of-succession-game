class_name InscriptionEffectId
extends RefCounted
## 刻印の効果のID（例：追撃、初期刻印の専用弱効果）。表示名とは別の不変の値で、書式は CardId と同じ。値は String で持ち、空文字は「未指定」。

static func is_valid(value: String) -> bool:
	return IdFormat.is_snake_case(value)
