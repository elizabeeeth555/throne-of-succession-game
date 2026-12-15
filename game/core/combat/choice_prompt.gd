class_name ChoicePrompt
extends RefCounted
## 使用の前に必ず選ばせる選択1つ。選択肢は実マナで、選んだ値は実マナのID（int）。
## 選択肢の個体が同じ種類（色・持ち越し）のものは、どれを選んでも同じ結果になる。
## 色も選ばせる選択（再編・調律）は、選んだ値が {"mana": ID, "color": 変える色} の辞書になる。
## 調律の特殊強化は、さらに引く色 "draw"（draw_colors のどれか）を選ばせる（選べる色があるときだけ）。

## 選択の種類（ChoicePromptKind）。
var kind: int
## 選択肢（実マナ）。1個以上。再編の候補は、候補の袋の位置をIDにした仮のマナ（面・強化は袋の個体のもの）で表す。
var options: Array[Mana]
## 待機効果が求める選択ならその待機効果のキー。カード本体が求める選択なら空。
var pending_key: String = ""
## 選んだマナに加えて、変える色（赤・青・黄。元と同じ色は選べない）も選ばせるか。
var chooses_color: bool = false
## 調律の特殊強化で引く色の選択肢（面。赤・青・黄・白）。空なら引く色は選ばせない。
var draw_colors: Array[int] = []


func _init(p_kind: int = ChoicePromptKind.RETURN_PAID_RED, p_options: Array[Mana] = []) -> void:
	kind = p_kind
	options = p_options


## この値が選択として成り立つか。単純な選択は選択肢の実マナのID、色も選ばせる選択は辞書。
func accepts(choice: Variant) -> bool:
	if not chooses_color:
		return typeof(choice) == TYPE_INT and options.any(func(mana: Mana) -> bool: return mana.id == choice)
	if not (choice is Dictionary):
		return false
	var dictionary: Dictionary = choice
	var allowed: Array[String] = ["mana", "color"]
	if not draw_colors.is_empty():
		allowed.append("draw")
	if dictionary.size() != allowed.size():
		return false
	for key in allowed:
		if not dictionary.has(key) or typeof(dictionary[key]) != TYPE_INT:
			return false
	var target: Mana = find_option(dictionary["mana"])
	if target == null or not colors_for(target).has(dictionary["color"]):
		return false
	return draw_colors.is_empty() or draw_colors.has(dictionary["draw"])


## このIDの選択肢のマナ。なければ null。
func find_option(mana_id: int) -> Mana:
	for mana in options:
		if mana.id == mana_id:
			return mana
	return null


## この選択肢のマナを変えられる色（赤・青・黄のうち元と違うもの。白・爆弾は赤・青・黄のどれでも）。
static func colors_for(mana: Mana) -> Array[int]:
	var result: Array[int] = []
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		if color != mana.color:
			result.append(color)
	return result


## 選んだ値（実マナのID、または色も選ぶ選択の辞書）を、要求の該当する場所（カード本体の選択、または待機効果の選択）へ入れる。
func apply_to(request: PlayRequest, value: Variant) -> void:
	if pending_key == "":
		request.choice = value
	else:
		request.pending_choices[pending_key] = value
