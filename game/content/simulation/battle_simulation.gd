class_name BattleSimulation
extends RefCounted
## 戦闘シミュレーション（M4-SIM-001）の構成。バランス調整用で、ランから完全に独立している（ランの状態・自動保存に触れない）。
## 構成はこのファイルの定義だけを変えれば変えられる：敵・敵HP・英雄のメイン／サイド・袋・刻印・HP・回数。

## 戦う敵（初代王）。本編の定義は変えず、HPだけシミュレーション用に差し替えて使う。
const ENEMY_ID: String = EnemyRoster.FIRST_KING
const ENEMY_HP: int = 75
const HERO_HP: int = 40
## 英雄の袋（赤・青・黄の個数）。
const BAG_RED: int = 3
const BAG_BLUE: int = 3
const BAG_YELLOW: int = 3
## 英雄の抽選数とプール上限（本編の英雄と同じ）。
const DRAW_COUNT: int = 3
const MAX_POOL_SIZE: int = 2
## 3流派プール検証（M4-SIM-002）の手札の枚数。
const POOL_HAND_SIZE: int = WaitingQueueHandRule.HAND_SIZE
## 3流派プール検証のデッキを作る乱数の種に混ぜる値（戦闘の乱数と同じ種から別の流れを作る）。
const _DECK_SEED_MIX: int = 0x5DEECE66D
## 使用回数：基本カード・通常カード・レアカード。
const USES_BASIC: int = 3
const USES_COMMON: int = 2
const USES_RARE: int = 1

## 英雄のメイン5枚（戦闘開始時の手札。この順）。
static var main_cards: Array[CardDefinition] = [
	CardCatalog.basic_attack, CardCatalog.basic_defense, CardCatalog.power_strike, CardCatalog.ignite, CardCatalog.three_colors,
]
## 英雄のサイド4枚（補充する順）。
static var side_cards: Array[CardDefinition] = [
	CardCatalog.slash, CardCatalog.ward, CardCatalog.amplify, CardCatalog.tenjin,
]
## 循環制版のデッキ10枚（列の初期順）。結界は2枚（別の個体）。
static var circulation_cards: Array[CardDefinition] = [
	CardCatalog.basic_attack, CardCatalog.basic_defense, CardCatalog.ignite, CardCatalog.slash, CardCatalog.ward,
	CardCatalog.three_colors, CardCatalog.power_strike, CardCatalog.ward, CardCatalog.amplify, CardCatalog.tenjin,
]
## 刻印：同調（赤）。効果は本編の力の初期刻印と同じ。
static var inscription: Inscription = Inscription.new(HeroLoadout.ATTUNEMENT, ManaColor.RED, HeroLoadout.STARTER_DAMAGE)


## 戦闘の敵（HPをシミュレーション用に差し替えた条件を含む）。本編の定義とは別の値なので、本編のHPは変わらない。
static func enemy() -> EnemyDefinition:
	var base: EnemyDefinition = EnemyCatalog.find(ENEMY_ID)
	var setup: CombatantSetup = base.setup.copy()
	setup.hp = ENEMY_HP
	return EnemyDefinition.create(base.id, base.name, setup, base.strategy)


## 1回の戦闘で使う、英雄の手札と使用回数の規則。規則は戦闘ごとの状態を持つので、戦闘ごとに呼ぶ。
## 戻り値は {"hero": CombatantSetup, "rule": UsageCountHandRule}。作れなければ null。
static func create_hero() -> Dictionary:
	var next_id: int = 1
	var hand: Array[Playable] = []
	var side: Array[Playable] = []
	var limits: Dictionary = {}
	for definition in main_cards:
		var card := CardInstance.new(next_id, definition, false)
		hand.append(card)
		limits[card.key] = uses_of(definition)
		next_id += 1
	for definition in side_cards:
		var card := CardInstance.new(next_id, definition, false)
		side.append(card)
		limits[card.key] = uses_of(definition)
		next_id += 1

	var combat_inscription: CombatInscription = InscriptionCatalog.build(inscription)
	if combat_inscription == null:
		return {}
	var rule: UsageCountHandRule = UsageCountHandRule.create(hand, side, limits)
	if rule == null:
		return {}
	var setup := CombatantSetup.new(HERO_HP, hand, _bag(), DRAW_COUNT, MAX_POOL_SIZE, [] as Array[CombatantTrait], false, combat_inscription)
	return {"hero": setup, "rule": rule}


## 循環制版の1回の戦闘で使う、英雄の手札の規則。hand_size は手札の枚数（CirculationHandRule.HAND_SIZES）。
## 戻り値は {"hero": CombatantSetup, "rule": CirculationHandRule}。作れなければ空。
static func create_circulation_hero(hand_size: int) -> Dictionary:
	var deck: Array[Playable] = []
	var next_id: int = 1
	for definition in circulation_cards:
		deck.append(CardInstance.new(next_id, definition, false))
		next_id += 1
	var combat_inscription: CombatInscription = InscriptionCatalog.build(inscription)
	var rule: CirculationHandRule = CirculationHandRule.create(deck, hand_size)
	if combat_inscription == null or rule == null:
		return {}
	var setup := CombatantSetup.new(HERO_HP, rule.initial_hand(), _bag(), DRAW_COUNT, MAX_POOL_SIZE, [] as Array[CombatantTrait], false, combat_inscription)
	return {"hero": setup, "rule": rule}


## 3流派プール検証（M4-SIM-002）の1回の戦闘で使う、英雄の構成と手札の規則。
## style は流派（力・護・技）。デッキは流派のプール（通常＋レア）から、同じカード最大3枚の重複可で10枚を seed_value から無作為に作る
## （同じ種・同じ流派なら同じデッキ。再戦は新しい種で作り直す）。袋は流派初期袋、刻印は流派の初期刻印、HPは40、バリア・反撃値は次の自ターン開始で半減する。
## 戻り値は {"hero": CombatantSetup, "rule": WaitingQueueHandRule, "deck": Array[CardDefinition]}。作れなければ空。
static func create_pool_hero(style: int, seed_value: int) -> Dictionary:
	if style != CardStyle.POWER and style != CardStyle.GUARD and style != CardStyle.TECHNIQUE:
		push_error("流派は力・護・技のいずれかです：%d" % style)
		return {}
	var definitions: Array[CardDefinition] = SimulationPool.generate_deck(style, DeterministicRandom.from_seed(seed_value ^ _DECK_SEED_MIX))
	var deck: Array[Playable] = []
	var next_id: int = 1
	for definition in definitions:
		deck.append(CardInstance.new(next_id, definition, false))
		next_id += 1
	var kit: StarterKit = HeroLoadout.kit(style)
	var combat_inscription: CombatInscription = InscriptionCatalog.build(kit.inscription) if kit != null else null
	var rule: WaitingQueueHandRule = WaitingQueueHandRule.create(deck, POOL_HAND_SIZE)
	if combat_inscription == null or rule == null:
		return {}
	var setup := CombatantSetup.new(HERO_HP, rule.initial_hand(), SimulationPool.bag_of(style), DRAW_COUNT, MAX_POOL_SIZE, [] as Array[CombatantTrait], false, combat_inscription, true, HERO_HP)
	return {"hero": setup, "rule": rule, "deck": definitions}


## カードの使用回数（基本3・通常2・レア1）。
static func uses_of(definition: CardDefinition) -> int:
	if RewardCatalog.is_basic(definition.id):
		return USES_BASIC
	if RewardCatalog.is_rare(definition.id):
		return USES_RARE
	return USES_COMMON


static func _bag() -> Array[int]:
	var tokens: Array[int] = []
	for i in BAG_RED:
		tokens.append(ManaColor.RED)
	for i in BAG_BLUE:
		tokens.append(ManaColor.BLUE)
	for i in BAG_YELLOW:
		tokens.append(ManaColor.YELLOW)
	return tokens
