class_name ChoicePrompt
extends RefCounted
## 使用の前に必ず選ばせる選択1つ。選択肢は実マナで、選んだ値は実マナのID（int）。
## 選択肢の個体が同じ種類（色・持ち越し）のものは、どれを選んでも同じ結果になる。

## 選択の種類（ChoicePromptKind）。
var kind: int
## 選択肢（実マナ）。1個以上。
var options: Array[Mana]
## 待機効果が求める選択ならその待機効果のキー。カード本体が求める選択なら空。
var pending_key: String = ""


func _init(p_kind: int = ChoicePromptKind.RETURN_PAID_RED, p_options: Array[Mana] = []) -> void:
	kind = p_kind
	options = p_options


## この値が選択肢の実マナのIDか。
func accepts(choice: Variant) -> bool:
	return typeof(choice) == TYPE_INT and options.any(func(mana: Mana) -> bool: return mana.id == choice)


## 選んだ実マナのIDを、要求の該当する場所（カード本体の選択、または待機効果の選択）へ入れる。
func apply_to(request: PlayRequest, mana_id: int) -> void:
	if pending_key == "":
		request.choice = mana_id
	else:
		request.pending_choices[pending_key] = mana_id
