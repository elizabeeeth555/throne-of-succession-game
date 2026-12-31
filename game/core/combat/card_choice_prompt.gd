class_name CardChoicePrompt
extends ChoicePrompt
## カードを選ばせる選択（M4-SIM-002 の整列・底送り・サーチ）。選択肢は実マナではなくカードで、選んだ値はカードの個体IDの配列。
## ordered なら選んだ順が意味を持つ（整列の「上から」の順）。

## 選択肢のカード（デッキの上から、または使用済みの使用順に並ぶ）。
var cards: Array[Playable] = []
## 選ぶ枚数。
var pick_count: int = 1
## 選んだ順が意味を持つか。
var ordered: bool = false


func _init(p_kind: int = ChoicePromptKind.REORDER_DECK_TOP, p_cards: Array[Playable] = [], p_pick_count: int = 1, p_ordered: bool = false) -> void:
	super(p_kind, [] as Array[Mana])
	cards = p_cards
	pick_count = p_pick_count
	ordered = p_ordered


func accepts(choice: Variant) -> bool:
	if not (choice is Array):
		return false
	var picked: Array = choice
	if picked.size() != pick_count:
		return false
	var seen: Dictionary = {}
	for key in picked:
		if typeof(key) != TYPE_INT or seen.has(key) or find_card(key) == null:
			return false
		seen[key] = true
	return true


## この個体IDの選択肢のカード。なければ null。
func find_card(key: Variant) -> Playable:
	for card in cards:
		if card.key == key:
			return card
	return null
