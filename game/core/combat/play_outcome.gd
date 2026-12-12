class_name PlayOutcome
extends RefCounted
## Battle.play の結果。使えたら error は空で、paid に支払った実マナ（印字コストの左から右の順）が入る。
## 使えなかったら error に理由が入り、状態は何も変わっていない。

var error: String
var paid: Array[Mana]


func _init(p_paid: Array[Mana] = [], p_error: String = "") -> void:
	paid = p_paid
	error = p_error


func is_ok() -> bool:
	return error == ""
