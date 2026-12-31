extends GutTest
## 3流派プール検証（M4-SIM-002）：プールの構成（全47種）・デッキ生成・袋・英雄の構成・本編への非干渉。

const _POWER_NAMES: Array[String] = [
	"強撃", "斬撃", "自傷撃", "痛み乗せ", "連刃", "破壁撃", "吸収撃", "粉砕撃", "貫通撃", "血代撃", "渇望撃", "渇血", "重撃", "点火", "天尽", "戦火"]
const _GUARD_NAMES: Array[String] = [
	"迎撃", "結界", "結界展延", "構え突き", "重迎撃", "大結界", "盾打", "護壁解放", "結界倍化", "攻防一体", "結界砲", "抽選結界", "結界消費撃", "鏡界", "守護の誓い"]
const _TECHNIQUE_NAMES: Array[String] = [
	"反転", "連環", "三枚読み", "巡り札", "出戻り", "響き札", "予約砲", "分岐術", "変色撃", "爆撃", "再編", "計算撃", "三原色", "転位出口", "再演", "サーチ"]


func _names(cards: Array[CardDefinition]) -> Array:
	return cards.map(func(d: CardDefinition) -> String: return d.name)


func test_each_style_has_the_spec_cards_in_order() -> void:
	assert_eq(_names(SimulationPool.cards_of(CardStyle.POWER)), _POWER_NAMES)
	assert_eq(_names(SimulationPool.cards_of(CardStyle.GUARD)), _GUARD_NAMES)
	assert_eq(_names(SimulationPool.cards_of(CardStyle.TECHNIQUE)), _TECHNIQUE_NAMES)
	assert_eq(SimulationPool.all_cards().size(), 47)


func test_rare_counts_are_two_per_style_and_the_rest_are_common() -> void:
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		var rares := SimulationPool.cards_of(style).filter(func(d: CardDefinition) -> bool: return SimulationPool.is_rare(d))
		assert_eq(rares.size(), 2)
	assert_eq(_names(SimulationPool.cards_of(CardStyle.POWER).filter(SimulationPool.is_rare)), ["天尽", "戦火"])
	assert_eq(_names(SimulationPool.cards_of(CardStyle.GUARD).filter(SimulationPool.is_rare)), ["鏡界", "守護の誓い"])
	assert_eq(_names(SimulationPool.cards_of(CardStyle.TECHNIQUE).filter(SimulationPool.is_rare)), ["再演", "サーチ"])


func test_every_card_belongs_to_its_style_and_ids_are_unique() -> void:
	var ids: Dictionary = {}
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		for definition in SimulationPool.cards_of(style):
			assert_eq(definition.style, style, definition.name)
			ids[definition.id] = true
	assert_eq(ids.size(), 47)


func test_unimplemented_cards_are_the_stage_two_ones_and_only_in_technique() -> void:
	assert_eq(SimulationPool.unimplemented_of(CardStyle.POWER).size(), 0)
	assert_eq(SimulationPool.unimplemented_of(CardStyle.GUARD).size(), 0)
	assert_eq(_names(SimulationPool.unimplemented_of(CardStyle.TECHNIQUE)), [
		"反転", "連環", "三枚読み", "巡り札", "出戻り", "響き札", "予約砲", "計算撃", "三原色", "転位出口", "再演", "サーチ"])


func test_main_definitions_that_differ_are_not_changed() -> void:
	var main_costs := {
		"intercept": [CostSlot.BLUE, CostSlot.ANY], "shield_bash": [CostSlot.RED], "mirror_realm": [CostSlot.BLUE, CostSlot.BLUE],
		"guardian_oath": [CostSlot.BLUE], "bombard": [CostSlot.YELLOW, CostSlot.RED], "reorganize": [CostSlot.YELLOW], "three_colors": [CostSlot.YELLOW],
	}
	for id: String in main_costs:
		assert_eq(CardCatalog.get_definition(id).cost, main_costs[id], id)
	for definition in SimulationPool.all_cards():
		if definition.id.begins_with("sim_"):
			assert_false(CardCatalog.contains(definition.id), "シミュレーション専用の定義は本編のカタログに入れない")


func test_bags_match_the_style_initial_bags() -> void:
	var expected := {
		CardStyle.POWER: [4, 2, 3],
		CardStyle.GUARD: [3, 4, 2],
		CardStyle.TECHNIQUE: [2, 3, 4],
	}
	for style: int in expected:
		var bag := SimulationPool.bag_of(style)
		assert_eq(bag.size(), 9)
		assert_eq([bag.count(ManaColor.RED), bag.count(ManaColor.BLUE), bag.count(ManaColor.YELLOW)], expected[style])


func test_a_deck_has_ten_cards_with_at_most_three_copies_from_the_pool() -> void:
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		for seed_value in 40:
			var deck := SimulationPool.generate_deck(style, DeterministicRandom.from_seed(seed_value))
			var counts: Dictionary = {}
			for definition in deck:
				counts[definition.id] = counts.get(definition.id, 0) + 1
				assert_true(SimulationPool.cards_of(style).has(definition))
			assert_eq(deck.size(), 10)
			assert_lte(counts.values().max(), 3)


func test_the_same_seed_gives_the_same_deck_and_different_seeds_vary() -> void:
	var first := SimulationPool.generate_deck(CardStyle.POWER, DeterministicRandom.from_seed(7))
	var again := SimulationPool.generate_deck(CardStyle.POWER, DeterministicRandom.from_seed(7))
	assert_eq(_names(first), _names(again))
	var decks: Dictionary = {}
	for seed_value in 20:
		decks[str(_names(SimulationPool.generate_deck(CardStyle.POWER, DeterministicRandom.from_seed(seed_value))))] = true
	assert_gt(decks.size(), 10)


func test_every_pool_card_appears_across_many_decks_including_rares() -> void:
	var seen: Dictionary = {}
	for seed_value in 200:
		for definition in SimulationPool.generate_deck(CardStyle.TECHNIQUE, DeterministicRandom.from_seed(seed_value)):
			seen[definition.id] = true
	assert_eq(seen.size(), 16)


func test_pool_hero_has_the_style_bag_hp_40_hand_of_three_and_halving() -> void:
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		var built := BattleSimulation.create_pool_hero(style, 321)
		var setup: CombatantSetup = built["hero"]
		var rule: WaitingQueueHandRule = built["rule"]
		assert_eq(setup.hp, 40)
		assert_eq(setup.max_hp, 40)
		assert_true(setup.halves_barrier)
		assert_eq(setup.playables.size(), 3)
		assert_eq(rule.deck_cards().size(), 7)
		assert_eq(setup.draw_count, 3)
		assert_eq(setup.max_pool_size, 2)
		assert_eq(setup.bag_composition, SimulationPool.bag_of(style))
		assert_not_null(setup.inscription)
		assert_eq((built["deck"] as Array).size(), 10)


func test_pool_hero_hand_is_the_first_three_of_the_generated_deck() -> void:
	var built := BattleSimulation.create_pool_hero(CardStyle.GUARD, 99)
	var deck: Array = built["deck"]
	var hand: Array[Playable] = (built["hero"] as CombatantSetup).playables
	for i in 3:
		assert_eq((hand[i] as CardInstance).definition, deck[i])
	var rest: Array[Playable] = (built["rule"] as WaitingQueueHandRule).deck_cards()
	for i in 7:
		assert_eq((rest[i] as CardInstance).definition, deck[3 + i])


func test_pool_hero_battle_uses_the_first_king_with_hp_75() -> void:
	var built := BattleSimulation.create_pool_hero(CardStyle.POWER, 5)
	var enemy := BattleSimulation.enemy()
	var session := BattleSession.create(built["hero"], enemy.setup, enemy.strategy, 5, built["rule"])
	assert_not_null(session)
	assert_eq(session.battle.enemy.hp, 75)
	assert_eq(session.battle.hero.hp, 40)
	assert_eq(EnemyCatalog.first_king.setup.hp, 85, "本編の敵は変えない")


func test_pool_hero_rejects_a_non_style() -> void:
	assert_true(BattleSimulation.create_pool_hero(CardStyle.COMMON, 1).is_empty())
	assert_push_error_count(1)
