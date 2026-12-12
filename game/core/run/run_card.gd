class_name RunCard
extends RefCounted
## ランで所持するカード1枚（個体）。定義への参照は持たず、種類IDと強化の有無だけで表す（戦闘へ渡すときに定義を引く）。

var id: int
## 種類ID（CardId の書式）。
var card: String
var is_upgraded: bool


func _init(p_id: int = 0, p_card: String = "", p_is_upgraded: bool = false) -> void:
	id = p_id
	card = p_card
	is_upgraded = p_is_upgraded


func equals(other: RunCard) -> bool:
	return other != null and id == other.id and card == other.card and is_upgraded == other.is_upgraded
