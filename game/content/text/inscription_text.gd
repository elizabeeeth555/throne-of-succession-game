class_name InscriptionText
extends RefCounted
## 刻印の表示用の短い文。「同調（赤）：即時通常ダメージ1」の形。

const _CONDITIONS: Dictionary = {
	InscriptionCatalog.MODULATION: "転調",
	InscriptionCatalog.ATTACK_DEFENSE: "攻守",
	InscriptionCatalog.GROUNDWORK: "布石",
	InscriptionCatalog.ATTUNEMENT: "同調",
	InscriptionCatalog.ENSEMBLE: "連奏",
	InscriptionCatalog.EXHAUST: "出し切り",
	InscriptionCatalog.CHAIN_SLASH: "連斬",
	InscriptionCatalog.TRICOLOR: "三彩",
	InscriptionCatalog.FULL_POWER: "全力",
	InscriptionCatalog.CHARGE: "蓄力",
	InscriptionCatalog.IRON_WALL: "鉄壁",
}

## 条件の判定の説明（刻印の画面・資料用の短い文）。
const _CONDITION_RULES: Dictionary = {
	InscriptionCatalog.MODULATION: "連続した2カードの支払い色が重ならない",
	InscriptionCatalog.ATTACK_DEFENSE: "攻撃カードと防御カードを使用",
	InscriptionCatalog.GROUNDWORK: "プール由来のマナを1個以上支払う",
	InscriptionCatalog.ATTUNEMENT: "指定色を異なる2回の支払いで使用",
	InscriptionCatalog.ENSEMBLE: "同一ターンに3カード使用",
	InscriptionCatalog.EXHAUST: "当ターン抽選のマナを合計3個以上支払う",
	InscriptionCatalog.CHAIN_SLASH: "名前の異なる攻撃カード2枚が、それぞれ敵のHPかバリアを減らす",
	InscriptionCatalog.TRICOLOR: "赤・青・黄をすべて支払う",
	InscriptionCatalog.FULL_POWER: "合計4マナ以上を支払う",
	InscriptionCatalog.CHARGE: "プール由来のマナを2個支払う",
	InscriptionCatalog.IRON_WALL: "自ターン中のバリア獲得が合計8以上",
}

const _EFFECTS: Dictionary = {
	InscriptionCatalog.PURSUIT: "即時通常3ダメージ",
	InscriptionCatalog.PROTECTION: "即時バリア3",
	InscriptionCatalog.EMPOWER: "次カードの正のダメージ／バリア+3",
	InscriptionCatalog.SHATTER: "敵バリアを最大5除去（バリア0なら通常2ダメージ）",
	InscriptionCatalog.RECOLOR: "次カードの支払い実マナ1個を任意色扱い",
	InscriptionCatalog.PIERCE: "次の攻撃カードの直接ダメージのうち最大5を貫通",
	InscriptionCatalog.RESTRAIN: "次の敵ターン中、敵の各攻撃ダメージ−2",
	InscriptionCatalog.REFLUX: "次カードの支払いマナ1個を選んで返却",
	InscriptionCatalog.EXTRACT: "即時に追加抽選1",
	InscriptionCatalog.SMASH: "即時通常7ダメージ",
	HeroLoadout.STARTER_DAMAGE: "即時通常ダメージ1",
	HeroLoadout.STARTER_BARRIER: "バリア1",
	HeroLoadout.STARTER_NEXT_CARD_BONUS: "次カードの正のダメージ／バリア1加算",
}

const _COLOR_NAMES: Dictionary = {
	ManaColor.RED: "赤",
	ManaColor.BLUE: "青",
	ManaColor.YELLOW: "黄",
}


## 条件の表示名。名前を持たない条件なら push_error して空文字。
static func condition_name(condition: String) -> String:
	if not _CONDITIONS.has(condition):
		push_error("条件の名前がありません：%s" % condition)
		return ""
	return _CONDITIONS[condition]


## 効果の説明。文を持たない効果なら push_error して空文字。
static func effect_text(effect: String) -> String:
	if not _EFFECTS.has(effect):
		push_error("効果の文がありません：%s" % effect)
		return ""
	return _EFFECTS[effect]


## 色の表示名（赤・青・黄）。
static func color_name(color: int) -> String:
	return _COLOR_NAMES.get(color, "")


## 条件の判定の説明。文を持たない条件なら push_error して空文字。
static func condition_rule(condition: String) -> String:
	if not _CONDITION_RULES.has(condition):
		push_error("条件の説明がありません：%s" % condition)
		return ""
	return _CONDITION_RULES[condition]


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


## 刻印の詳細（閲覧用）。条件の名前と判定の説明、効果の説明を改行で並べる。文を持たなければ push_error して空文字。
static func detail(inscription: Inscription) -> String:
	if not can_describe(inscription):
		push_error("刻印の条件または効果の文がありません。")
		return ""
	var color_text: String = ""
	if inscription.condition_color != null:
		color_text = "（%s）" % _COLOR_NAMES[inscription.condition_color]
	return "条件　%s%s：%s\n効果　%s" % [_CONDITIONS[inscription.condition], color_text, _CONDITION_RULES[inscription.condition], _EFFECTS[inscription.effect]]
