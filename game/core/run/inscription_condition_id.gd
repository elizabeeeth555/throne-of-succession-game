class_name InscriptionConditionId
extends RefCounted
## 刻印の条件のID（例：同調）。表示名とは別の不変の値で、書式は CardId と同じ。値は String で持ち、空文字は「未指定」。

static func is_valid(value: String) -> bool:
	return IdFormat.is_snake_case(value)
