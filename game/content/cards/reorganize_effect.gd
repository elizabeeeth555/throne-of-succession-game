class_name ReorganizeEffect
extends CardEffect
## 再編：自分の現在の袋から、異なる個体を最大2個（強化後3個）ランダムに提示し、使用者が1個を赤・青・黄の1色（通常色は別の色）へ変える。
## 袋が空なら先に補充用構成で補充する。変えた個体は袋に残り（抽選・消費はしない）、補充用構成の対応する1個と予約袋の対応する個体も同じ色に変わる（戦闘限り）。
## 候補は提示した時点の状態から決まり、キャンセルでは乱数・マナ・カードを消費しない（候補を出す効果の共通の仕組み）。
## 選択（Usage.choice）は {"mana": 候補の袋の位置, "color": 変える色}。

## 提示する候補の数（通常, 強化後）。
var candidate_count: Upgradable


static func create(p_candidate_count: Upgradable) -> ReorganizeEffect:
	if p_candidate_count.normal <= 0 or p_candidate_count.upgraded <= 0:
		push_error("候補の数は1以上です。")
		return null
	var effect := ReorganizeEffect.new()
	effect.candidate_count = p_candidate_count
	return effect


func is_candidate_effect() -> bool:
	return true


## 候補は袋の位置（補充した後の中身の添字）。重ならないよう、残りから1個ずつ引く。
func create_candidates(usage: Usage, random: RandomSource) -> Array:
	var size: int = usage.user.bag.contents_after_refill().size()
	var positions: Array[int] = []
	for i in size:
		positions.append(i)
	var count: int = mini(candidate_count.get_value(usage.used.is_upgraded), size)
	var picked: Array = []
	for i in count:
		var j: int = i + random.next_below(size - i)
		var swap: int = positions[i]
		positions[i] = positions[j]
		positions[j] = swap
		picked.append(positions[i])
	return picked


func choice_prompt(usage: Usage) -> ChoicePrompt:
	if usage.candidates.is_empty():
		return null
	var tokens: Array[int] = usage.user.bag.contents_after_refill()
	var options: Array[Mana] = []
	for position: int in usage.candidates:
		options.append(Mana.new(position, BagToken.face(tokens[position]), false, BagToken.enhancement(tokens[position])))
	var prompt := ChoicePrompt.new(ChoicePromptKind.REORGANIZE_BAG_MANA, options)
	prompt.chooses_color = true
	return prompt


func find_error(usage: Usage) -> String:
	return "" if usage.candidates.size() > 0 else "再編できる袋の個体がありません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	var choice: Dictionary = usage.choice
	context.reorganize_own_bag(choice["mana"], choice["color"])
