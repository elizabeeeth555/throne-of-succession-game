class_name PlayCheck
extends RefCounted
## 使用の合法性の判定結果。使えるなら usage に使用の内容が入り、error は空。使えないなら usage は null で、error に理由が入る。

var usage: Usage
var error: String


func _init(p_usage: Usage = null, p_error: String = "") -> void:
	usage = p_usage
	error = p_error


func is_ok() -> bool:
	return error == "" and usage != null
