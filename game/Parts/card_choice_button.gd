class_name CardChoiceButton
extends Button
## 選択肢になるカード1枚のボタン（整列・底送り・サーチ。M4-SIM-002）。名前とコストを出し、選んでいれば金枠＋✓（ChoiceState）、順番を選ぶ選択では選んだ順の番号を添える。
## 見た目は CardChoiceButton.tscn と Theme、ここは文字と選択状態の反映だけ。

const SCENE_PATH: String = "res://Parts/CardChoiceButton.tscn"


static func create() -> CardChoiceButton:
	return (load(SCENE_PATH) as PackedScene).instantiate() as CardChoiceButton


## card の名前とコストを出す。order が1以上なら選んでいる（順番を選ぶ選択では、その番号を名前の前に付ける）。numbered が偽なら番号は付けない。
func show_card(card: Playable, order: int, numbered: bool) -> void:
	var prefix: String = "%d．" % order if numbered and order > 0 else ""
	text = "%s%s（%s）" % [prefix, PlayableText.name_of(card), PlayableText.cost_text(card.cost)]
	tooltip_text = PlayableText.describe(card)
	ChoiceState.apply(self, order > 0)
