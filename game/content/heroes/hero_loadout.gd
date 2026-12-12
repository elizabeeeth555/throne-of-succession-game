class_name HeroLoadout
extends RefCounted
## 英雄の流派ごとの初期構成：初期デッキと初期刻印。あわせて、英雄の名前・容姿の抽選のもとを持つ。
## HP・袋・抽選数・プール上限はランの状態（RunState）が持ち、戦闘の条件は RunState.create_hero_setup で作る。

## 刻印の条件「同調」。色は刻印ごとに持つ。
const ATTUNEMENT: String = "attunement"
## 力の初期刻印の効果：即時通常ダメージ1。
const STARTER_DAMAGE: String = "starter_damage"
## 護の初期刻印の効果：バリア1。
const STARTER_BARRIER: String = "starter_barrier"
## 技の初期刻印の効果：次カードの正のダメージ／バリア1加算。
const STARTER_NEXT_CARD_BONUS: String = "starter_next_card_bonus"

## 英雄の名前・容姿の抽選のもと（候補の生成は HeroSelection.generate）。
## 容姿は立ち絵の素材を引くキーで、素材はまだない（仮表示）。
static var looks: HeroLooks = HeroLooks.create(
	["ヴェルク", "エルナ", "シオン", "カイル", "ミラ", "トウマ", "セラ", "リオ"] as Array[String],
	["hero_a", "hero_b", "hero_c", "hero_d", "hero_e", "hero_f"] as Array[String])


## 流派の初期構成。デッキは基本攻撃2枚・基本防御1枚・基本補助1枚＋流派のカード1枚（力＝強撃、護＝受け流し、技＝分岐術）の編成順、
## 刻印は同調（流派の色）＋流派の専用弱効果。
## 流派が力・護・技でない場合（共通は英雄の流派ではない）は、push_error して null を返す。
static func kit(style: int) -> StarterKit:
	var style_card: CardDefinition
	var color: int
	var effect: String
	match style:
		CardStyle.POWER:
			style_card = CardCatalog.power_strike
			color = ManaColor.RED
			effect = STARTER_DAMAGE
		CardStyle.GUARD:
			style_card = CardCatalog.parry
			color = ManaColor.BLUE
			effect = STARTER_BARRIER
		CardStyle.TECHNIQUE:
			style_card = CardCatalog.branch_art
			color = ManaColor.YELLOW
			effect = STARTER_NEXT_CARD_BONUS
		_:
			push_error("英雄の流派は力・護・技のいずれかです：%d" % style)
			return null
	var deck: Array[String] = [
		CardCatalog.basic_attack.id, CardCatalog.basic_attack.id, CardCatalog.basic_defense.id, CardCatalog.basic_support.id, style_card.id,
	]
	return StarterKit.create(deck, Inscription.new(ATTUNEMENT, color, effect))
