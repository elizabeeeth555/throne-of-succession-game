class_name CardId
extends RefCounted
## カードの種類ID。表示名とは別の英小文字のスネークケース（例：heavy_blow）で、表示名を直してもセーブが壊れないよう不変に保つ。
## 値は String で持ち、この型は書式の検証だけを担う。空文字は「未指定」。

static func is_valid(value: String) -> bool:
	return IdFormat.is_snake_case(value)
