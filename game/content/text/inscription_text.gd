class_name InscriptionText
extends RefCounted
## 刻印の表示用の短い文。「同調（赤）：即時通常ダメージ1」の形。

const _CONDITIONS: Dictionary = {
	HeroLoadout.ATTUNEMENT: "同調",
}

const _EFFECTS: Dictionary = {
	HeroLoadout.STARTER_DAMAGE: "即時通常ダメージ1",
	HeroLoadout.STARTER_BARRIER: "バリア1",
	HeroLoadout.STARTER_NEXT_CARD_BONUS: "次カードの正のダメージ／バリア1加算",
}

const _COLOR_NAMES: Dictionary = {
	ManaColor.RED: "赤",
	ManaColor.BLUE: "青",
	ManaColor.YELLOW: "黄",
}


## 刻印の条件・効果がどちらも文を持つか（describe で出せるか）。
static func can_describe(inscription: Inscription) -> bool:
	return inscription != null and _CONDITIONS.has(inscription.condition) and _EFFECTS.has(inscription.effect)


## 刻印の文。文を持たない条件・効果なら push_error して空文字。
static func describe(inscription: Inscription) -> String:
	if not can_describe(inscription):
		push_error("刻印の条件または効果の文がありません。")
		return ""
	var color_text: String = ""
	if inscription.condition_color != null:
		color_text = "（%s）" % _COLOR_NAMES[inscription.condition_color]
	return "%s%s：%s" % [_CONDITIONS[inscription.condition], color_text, _EFFECTS[inscription.effect]]
