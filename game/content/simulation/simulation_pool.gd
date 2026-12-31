class_name SimulationPool
extends RefCounted
## 3流派プール検証（M4-SIM-002）のカードプール。シミュレーション専用で、本編のラン・報酬・カード定義には触れない。
## 力（通常14＋レア2）・護（通常13＋レア2）・技（通常14＋レア2）の全47種。数値・コストが本編の定義と違うカードは、
## 本編の定義を変えず、ここにシミュレーション用の定義を別に持つ（id は sim_ を頭に付ける）。本編と同じカードは本編の定義を使う。
## 第2段階で実装する列操作系などは、効果の implemented が false（SimCardEffect）。画面で未実装と分かる。

## 戦闘開始時にデッキへ入れる枚数と、同じカードの最大枚数。
const DECK_SIZE: int = 10
const MAX_COPIES: int = 3

## 流派ごとのカード（通常→レアの順）。
static var power_cards: Array[CardDefinition] = _power()
static var guard_cards: Array[CardDefinition] = _guard()
static var technique_cards: Array[CardDefinition] = _technique()

## レアカードの種類ID（力は天尽・戦火、護は鏡界・守護の誓い、技は再演・サーチ）。
const _RARE_IDS: Array[String] = ["tenjin", "warfire", "sim_mirror_realm", "sim_guardian_oath", "sim_replay", "sim_search"]


## 流派（力・護・技）の通常＋レアのカード。流派が力・護・技でなければ push_error して空。
static func cards_of(style: int) -> Array[CardDefinition]:
	match style:
		CardStyle.POWER:
			return power_cards
		CardStyle.GUARD:
			return guard_cards
		CardStyle.TECHNIQUE:
			return technique_cards
	push_error("流派は力・護・技のいずれかです：%d" % style)
	return []


## 3流派すべてのカード（力・護・技の順）。
static func all_cards() -> Array[CardDefinition]:
	var result: Array[CardDefinition] = []
	result.append_array(power_cards)
	result.append_array(guard_cards)
	result.append_array(technique_cards)
	return result


static func is_rare(definition: CardDefinition) -> bool:
	return _RARE_IDS.has(definition.id)


## 効果が第1段階で実装済みか。未実装（第2段階）のカードは false。
static func is_implemented(definition: CardDefinition) -> bool:
	return not (definition.effect is SimCardEffect) or (definition.effect as SimCardEffect).implemented


## 流派の未実装カード（プールの順）。
static func unimplemented_of(style: int) -> Array[CardDefinition]:
	var result: Array[CardDefinition] = []
	for definition in cards_of(style):
		if not is_implemented(definition):
			result.append(definition)
	return result


## 流派の初期袋（赤・青・黄の並び）。力＝赤4・黄3・青2、護＝青4・赤3・黄2、技＝黄4・青3・赤2。
static func bag_of(style: int) -> Array[int]:
	var counts: Array[int]
	match style:
		CardStyle.POWER:
			counts = [4, 2, 3]
		CardStyle.GUARD:
			counts = [3, 4, 2]
		CardStyle.TECHNIQUE:
			counts = [2, 3, 4]
		_:
			push_error("流派は力・護・技のいずれかです：%d" % style)
			return []
	var tokens: Array[int] = []
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		for i in counts[color]:
			tokens.append(color)
	return tokens


## 流派のプールから、同じカードが MAX_COPIES 枚までの重複可で DECK_SIZE 枚をランダムに選ぶ（デッキの初期順）。
## プールの各カードを等確率で選び、上限に達したカードは除いて選び直す。乱数が同じ状態なら同じデッキになる。
static func generate_deck(style: int, random: RandomSource) -> Array[CardDefinition]:
	var deck: Array[CardDefinition] = []
	var pool: Array[CardDefinition] = cards_of(style).duplicate()
	var copies: Dictionary = {}
	while deck.size() < DECK_SIZE and not pool.is_empty():
		var picked: CardDefinition = pool[random.next_below(pool.size())]
		deck.append(picked)
		copies[picked.id] = copies.get(picked.id, 0) + 1
		if copies[picked.id] >= MAX_COPIES:
			pool.erase(picked)
	return deck


# --- 力 ---

static func _power() -> Array[CardDefinition]:
	var attack: int = CardKind.ATTACK
	var style: int = CardStyle.POWER
	return [
		CardCatalog.power_strike,
		CardCatalog.slash,
		_card("sim_self_harm", "自傷撃", attack, style, [CostSlot.ANY], SimCardEffect.create(
			"自分2ダメージ、敵6ダメージ", {"self_damage": 2, "damage": 6})),
		_card("sim_pain_boost", "痛み乗せ", attack, style, [CostSlot.RED], SimCardEffect.create(
			"4ダメージ、このターン自HPが減っていたら＋4",
			{"damage": 4, "damage_if": 8, "condition": SimCardEffect.Condition.HP_LOST})),
		_card("sim_chain_blade", "連刃", attack, style, [CostSlot.RED], SimCardEffect.create(
			"4ダメージ、このターン別カードで敵HPを削っていたら7ダメージ",
			{"damage": 4, "damage_if": 7, "condition": SimCardEffect.Condition.OTHER_CARD_HIT_HP})),
		_card("sim_wall_breaker", "破壁撃", attack, style, [CostSlot.YELLOW], SimCardEffect.create(
			"4ダメージ、このターン敵バリアを破壊していたら＋3",
			{"damage": 4, "damage_if": 7, "condition": SimCardEffect.Condition.BARRIER_BROKEN})),
		_card("sim_absorb_strike", "吸収撃", attack, style, [CostSlot.RED, CostSlot.ANY], SimCardEffect.create(
			"8ダメージ、吸収", {"damage": 8, "absorb": true})),
		_card("sim_crush_strike", "粉砕撃", attack, style, [CostSlot.YELLOW, CostSlot.ANY], SimCardEffect.create(
			"9ダメージ、粉砕", {"damage": 9, "crush": true})),
		_card("sim_pierce_strike", "貫通撃", attack, style, [CostSlot.RED, CostSlot.ANY], SimCardEffect.create(
			"6ダメージ、貫通", {"damage": 6, "piercing": true})),
		_card("sim_blood_price", "血代撃", attack, style, [CostSlot.ANY, CostSlot.ANY], SimCardEffect.create(
			"11ダメージ、ライフ代替", {"damage": 11, "substitute": SubstitutePayment.LIFE})),
		_card("sim_thirst_strike", "渇望撃", attack, style, [CostSlot.RED, CostSlot.RED, CostSlot.RED], SimCardEffect.create(
			"16ダメージ、HP20以下でコスト−2（右側から減る）",
			{"damage": 16, "cost_reduction_hp": 20, "cost_reduction_slots": 2})),
		_card("sim_thirst_blood", "渇血", CardKind.SUPPORT, style, [CostSlot.YELLOW], SimCardEffect.create(
			"このターン自HPが減っていたら4回復、そうでなければ2回復",
			{"heal": 2, "heal_if": 4, "condition": SimCardEffect.Condition.HP_LOST})),
		_card("sim_heavy_blow", "重撃", attack, style, [CostSlot.RED, CostSlot.RED], SimCardEffect.create(
			"12ダメージ", {"damage": 12})),
		CardCatalog.ignite,
		CardCatalog.tenjin,
		CardCatalog.warfire,
	]


# --- 護 ---

static func _guard() -> Array[CardDefinition]:
	var attack: int = CardKind.ATTACK
	var defense: int = CardKind.DEFENSE
	var style: int = CardStyle.GUARD
	return [
		_card("sim_intercept", "迎撃", defense, style, [CostSlot.BLUE], SimCardEffect.create(
			"バリア3、反撃", {"barrier": 3, "counter": true})),
		CardCatalog.ward,
		CardCatalog.barrier_extend,
		_card("sim_stance_thrust", "構え突き", attack, style, [CostSlot.RED], SimCardEffect.create(
			"3ダメージ、このターンにバリアを得ていたら＋3",
			{"damage": 3, "damage_if": 6, "condition": SimCardEffect.Condition.BARRIER_GAINED})),
		_card("sim_heavy_intercept", "重迎撃", defense, style, [CostSlot.BLUE, CostSlot.ANY], SimCardEffect.create(
			"バリア6、反撃", {"barrier": 6, "counter": true})),
		_card("sim_great_ward", "大結界", defense, style, [CostSlot.BLUE, CostSlot.ANY], SimCardEffect.create(
			"バリア8", {"barrier": 8})),
		_card("sim_shield_bash", "盾打", attack, style, [CostSlot.BLUE, CostSlot.ANY], SimCardEffect.create(
			"6＋現在バリアの半分ダメージ、結界代償",
			{"damage": 6, "damage_adds_half_barrier": true, "substitute": SubstitutePayment.BARRIER})),
		CardCatalog.barrier_release,
		_card("sim_ward_double", "結界倍化", defense, style, [CostSlot.YELLOW], SimCardEffect.create(
			"現在のバリアを2倍、使い切り", {"doubles_barrier": true, "exhausts": true})),
		_card("sim_guard_strike", "攻防一体", defense, style, [CostSlot.BLUE], SimCardEffect.create(
			"バリア3、結界刺撃", {"barrier": 3, "damage_equals_barrier_gained": true})),
		_card("sim_ward_cannon", "結界砲", attack, style, [CostSlot.RED, CostSlot.ANY], SimCardEffect.create(
			"8ダメージ、結界代償", {"damage": 8, "substitute": SubstitutePayment.BARRIER})),
		_card("sim_draw_ward", "抽選結界", defense, style, [CostSlot.YELLOW], SimCardEffect.create(
			"バリア3、追加抽選1", {"barrier": 3, "extra_draw": 1})),
		_card("sim_barrier_spend", "結界消費撃", attack, style, [CostSlot.BLUE], SimCardEffect.create(
			"バリア2を消費して5ダメージ（バリア1以下では使用不可）、結界連鎖",
			{"spend_barrier": 2, "damage": 5, "chain_draw": true})),
		# 鏡界（レア）。効果は本編と同じで、コストが青＋任意。
		_card("sim_mirror_realm", "鏡界", defense, style, [CostSlot.BLUE, CostSlot.ANY], MirrorRealmEffect.create(Upgradable.new(15, 15))),
		# 守護の誓い（レア）。効果は本編と同じで、コストが黄1。
		_card("sim_guardian_oath", "守護の誓い", defense, style, [CostSlot.YELLOW], GuardianOathEffect.create(3, 2, Upgradable.new(false, false))),
	]


# --- 技 ---

static func _technique() -> Array[CardDefinition]:
	var attack: int = CardKind.ATTACK
	var support: int = CardKind.SUPPORT
	var style: int = CardStyle.TECHNIQUE
	return [
		_pending("sim_reverse", "反転", support, style, [CostSlot.YELLOW],
			"入替＋バリア2／転位した時、バリア2", "入替・受け手", {"barrier": 2}),
		_pending("sim_link", "連環", attack, style, [CostSlot.YELLOW],
			"入替＋2ダメージ／トップから外れた時、手札に戻り追加抽選1", "入替・受け手", {"damage": 2}),
		_pending("sim_three_read", "三枚読み", support, style, [CostSlot.YELLOW, CostSlot.BLUE],
			"バリア3＋整列（上3枚）／転位した時、追加抽選1", "整列・受け手", {"barrier": 3}),
		_pending("sim_cycle_card", "巡り札", support, style, [CostSlot.BLUE],
			"バリア2＋底送り／使用済みから戻った時、バリア3", "底送り・受け手", {"barrier": 2}),
		_pending("sim_return_card", "出戻り", attack, style, [CostSlot.RED],
			"3ダメージ＋底送り／使用済みから戻った時、追加抽選1", "底送り・受け手", {"damage": 3}),
		_pending("sim_echo_card", "響き札", attack, style, [CostSlot.YELLOW],
			"2ダメージ＋底送り／手札で追加抽選があればそのターンコスト0", "底送り・受け手", {"damage": 2}),
		_pending("sim_reserve_cannon", "予約砲", attack, style, [CostSlot.YELLOW, CostSlot.RED],
			"7ダメージ＋整列（上2枚）／ターン開始時にトップならコスト0", "整列・受け手", {"damage": 7}),
		CardCatalog.branch_art,
		_card("sim_color_change", "変色撃", attack, style, [CostSlot.ANY, CostSlot.ANY], SimCardEffect.create(
			"7ダメージ、変色（任意の色で払える）", {"damage": 7})),
		_card("sim_bombard", "爆撃", support, style, [CostSlot.YELLOW, CostSlot.RED], SimCardEffect.create(
			"爆弾化（敵の袋のマナ1個を爆弾に。抽選時に枠を消費して8ダメージ、バリア適用、同時保有上限2）", {"places_bomb": true})),
		_card("sim_reorganize", "再編", support, style, [CostSlot.ANY], ReorganizeEffect.create(Upgradable.new(2, 2))),
		_pending("sim_calc_strike", "計算撃", attack, style, [CostSlot.YELLOW],
			"4ダメージ、使用済みが2色以上なら＋6", "色数条件", {"damage": 4}),
		_pending("sim_three_primary", "三原色", attack, style, [CostSlot.YELLOW],
			"使用済みに赤・青・黄が揃えば15ダメージ＋白化", "色数条件・白化", {}),
		_pending("sim_shift_exit", "転位出口", attack, style, [CostSlot.YELLOW],
			"このターン転位したカード1枚につき2ダメージ", "転位の数え上げ", {}),
		_pending("sim_replay", "再演", support, style, [CostSlot.YELLOW],
			"使用済みを全て使用した順の逆順でデッキトップへ、使い切り", "再演", {"exhausts": true}),
		_pending("sim_search", "サーチ", support, style, [CostSlot.YELLOW, CostSlot.BLUE],
			"デッキから好きな2枚を手札へ、使い切り", "サーチ", {"exhausts": true}),
	]


# 第2段階で実装する未実装のカード。既存の仕組みで賄える数値部分（params）だけを解決する。
static func _pending(id: String, card_name: String, kind: int, style: int, cost: Array[int], text: String, missing: String, params: Dictionary) -> CardDefinition:
	var all_params: Dictionary = params.duplicate()
	all_params["implemented"] = false
	all_params["missing"] = missing
	return _card(id, card_name, kind, style, cost, SimCardEffect.create(text, all_params))


static func _card(id: String, card_name: String, kind: int, style: int, cost: Array[int], effect: CardEffect) -> CardDefinition:
	return CardDefinition.create(id, card_name, kind, style, cost, effect)
