class_name TuneEffect
extends CardEffect
## 調律：支払いに使わない未使用の実マナ1個を、元と異なる色（赤・青・黄）へ変え、続けて自分の袋から1個を即時に抽選して、その自ターンの使えるマナに加える。
## 色を変えたマナは、持ち越しの資格・強化・保存の資格を保ち、保存しても次ターンまで変えた色のまま。支払いに使わない実マナがなければ使用不可。
## 特殊強化（調律＋）は、追加抽選の前に赤・青・黄・白から色を1つ指定して、袋からその色の1個を引く（袋にない色は選べない。選べる色がなければ通常の抽選）。
## 選択（Usage.choice）は {"mana": 変えるマナのID, "color": 変える色}、特殊強化で選べる色があれば "draw"（引く色）も加わる。

## 特殊強化で、引く色を指定できるか（通常, 強化後）。
var chooses_draw_color: Upgradable


static func create(p_chooses_draw_color: Upgradable) -> TuneEffect:
	return _create(p_chooses_draw_color)


static func _create(p_chooses_draw_color: Upgradable) -> TuneEffect:
	var effect := TuneEffect.new()
	effect.chooses_draw_color = p_chooses_draw_color
	return effect


## 支払いに使わない未使用の実マナ（変える対象）。
static func targets(usage: Usage) -> Array[Mana]:
	var result: Array[Mana] = []
	for mana in usage.user.available_mana:
		if not usage.paid.any(func(p: Mana) -> bool: return p.id == mana.id):
			result.append(mana)
	return result


func choice_prompt(usage: Usage) -> ChoicePrompt:
	var options: Array[Mana] = targets(usage)
	if options.is_empty():
		return null
	var prompt := ChoicePrompt.new(ChoicePromptKind.RETUNE_MANA, options)
	prompt.chooses_color = true
	if chooses_draw_color.get_value(usage.used.is_upgraded):
		var faces: Array[int] = []
		var tokens: Array[int] = usage.user.bag.contents_after_refill()
		for face in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW, ManaColor.WHITE]:
			if tokens.any(func(t: int) -> bool: return BagToken.face(t) == face):
				faces.append(face)
		prompt.draw_colors = faces
	return prompt


func find_error(usage: Usage) -> String:
	return "" if not targets(usage).is_empty() else "支払いに使わない未使用の実マナがありません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	var choice: Dictionary = usage.choice
	context.retune_own_mana(choice["mana"], choice["color"])
	context.draw_mana(choice.get("draw", -1))
