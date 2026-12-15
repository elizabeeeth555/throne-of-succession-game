extends RefCounted
## ランのテスト用の英雄・初期構成・敵の候補。ゲームの中身（content）からは切り離し、共通土台のテストが中身の変更に引きずられないようにする。
## IDの値は、保存データの互換のテストで読む保存例と同じものを使う。

const SENTRY: String = "soot_blade_sentry"
const CASTER: String = "faded_hexer"
const WARDEN: String = "ash_wall_warden"
const EXECUTIONER: String = "rust_executioner"
const ELITE_A: String = "black_glass_guard"
const ELITE_B: String = "ash_bell_priest"
const KING: String = "first_king"

const ATTUNEMENT: String = "attunement"

const STYLE_CARDS: Dictionary = {
	CardStyle.POWER: "power_strike",
	CardStyle.GUARD: "parry",
	CardStyle.TECHNIQUE: "branch_art",
}
const STYLE_COLORS: Dictionary = {
	CardStyle.POWER: ManaColor.RED,
	CardStyle.GUARD: ManaColor.BLUE,
	CardStyle.TECHNIQUE: ManaColor.YELLOW,
}
const STYLE_EFFECTS: Dictionary = {
	CardStyle.POWER: "starter_damage",
	CardStyle.GUARD: "starter_barrier",
	CardStyle.TECHNIQUE: "starter_next_card_bonus",
}

static var _encounters: EncounterTable = null


## 敵の候補：初戦は衛兵固定、序盤は衛兵／呪術師、中盤は通常敵4種、終盤は呪術師／守衛／処刑人、エリートは近衛／司祭の2種、王は初代王。
static func encounters() -> EncounterTable:
	if _encounters == null:
		_encounters = EncounterTable.create(SENTRY, [SENTRY, CASTER] as Array[String], [SENTRY, CASTER, WARDEN, EXECUTIONER] as Array[String],
			[CASTER, WARDEN, EXECUTIONER] as Array[String], [ELITE_A, ELITE_B] as Array[String], KING)
	return _encounters


static func hero(style: int = CardStyle.POWER) -> Hero:
	return Hero.create(style, "テストの英雄", "test_portrait")


## 流派の初期構成：基本攻撃2枚・基本防御1枚・基本補助1枚＋流派のカード1枚、刻印は同調（流派の色）＋流派の専用弱効果。
static func kit(style: int = CardStyle.POWER) -> StarterKit:
	var deck: Array[String] = ["basic_attack", "basic_attack", "basic_defense", "basic_support", STYLE_CARDS[style]]
	return StarterKit.create(deck, Inscription.new(ATTUNEMENT, STYLE_COLORS[style], STYLE_EFFECTS[style]))


static func start(seed_value: int = 1, style: int = CardStyle.POWER) -> RunState:
	return RunState.start(hero(style), kit(style), encounters(), seed_value)


## 保存データを読むときの照合先：初期構成とテスト用の報酬候補（reward_pool）に出てくるカード・刻印だけを「定義にある」ものとする。
static func save_content() -> RunSaveContent:
	var known_cards: Array[String] = ["basic_attack", "basic_defense", "basic_support", "power_strike", "parry", "branch_art"]
	known_cards.append_array(reward_pool().all_commons())
	known_cards.append_array(reward_pool().rares())
	var is_known_card := func(card: String) -> bool: return known_cards.has(card)
	var is_known_inscription := func(inscription: Inscription) -> bool:
		return inscription.condition == ATTUNEMENT and STYLE_EFFECTS.values().has(inscription.effect)
	return RunSaveContent.new(encounters(), is_known_card, is_known_inscription)


## テスト用のカード候補の母集団：力4・護4・技4の通常カード（流派ごとに c_<流派>_<番号>）とレア3種。実際のカードとは無関係。
static func reward_pool() -> RewardPool:
	var commons: Dictionary = {}
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		var ids: Array[String] = []
		for i in 4:
			ids.append("c_%s_%d" % [CardStyle.to_name(style).to_lower(), i])
		commons[style] = ids
	return RewardPool.create(commons, ["r_a", "r_b", "r_c"] as Array[String])


## 種類IDからテスト用のカード定義を引く（効果は持たない攻撃カード）。
static func resolve_card(card: String) -> CardDefinition:
	var cost: Array[int] = [CostSlot.RED]
	return CardDefinition.create(card, card, CardKind.ATTACK, CardStyle.COMMON, cost, load("res://test/unit/core/combat/combat_test_support.gd").DamageAndBarrierEffect.new(1, 0))


## 次のマスのうち、指定した枝（なければ最初の枝）へ入る。入ったマスを返す。
static func move_next(run: RunState, lane: int = 0) -> MapNode:
	var next: Array[MapNode] = run.map.next_of(run.current)
	var node: MapNode = next[0]
	for candidate in next:
		if candidate.id.lane == lane:
			node = candidate
			break
	var error: String = run.move_to(node.id, encounters())
	assert(error == "", error)
	return node


## 今のマスを終える：戦闘なら英雄のHPを hp_loss 減らして勝ち（報酬は見送る）、イベントならマップへ戻る。
static func clear(run: RunState, hp_loss: int = 0) -> void:
	var error: String
	if run.phase == RunPhase.BATTLE:
		error = run.finish_battle_hp(run.hp - hp_loss, 0)
		if error == "" and run.phase == RunPhase.REWARD:
			error = run.skip_reward()
	else:
		error = run.finish_event()
	assert(error == "", error)


## マップの位置。
static func id(row: int, lane: int = 0) -> MapNodeId:
	return MapNodeId.new(row, lane)


## マスの位置の並びを比べやすい文字列の並びにする。
static func keys_of(ids: Array) -> Array:
	return ids.map(func(i: MapNodeId) -> String: return i.key())


static func node_keys(nodes: Array) -> Array:
	return nodes.map(func(n: MapNode) -> String: return n.id.key())
