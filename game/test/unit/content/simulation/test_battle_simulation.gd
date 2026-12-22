extends GutTest
## 戦闘シミュレーションの構成（M4-SIM-001）：敵・HP・英雄の構成・回数制・本編への非干渉。

func _names(setup: CombatantSetup) -> Array:
	return setup.playables.map(func(p: Playable) -> String: return (p as CardInstance).definition.id)


func test_the_enemy_is_the_first_king_with_simulation_hp_and_the_main_definition_is_unchanged() -> void:
	var enemy := BattleSimulation.enemy()

	assert_eq(enemy.id, "first_king")
	assert_eq(enemy.setup.hp, 75)
	assert_eq(EnemyCatalog.first_king.setup.hp, 85)


func test_the_hero_has_the_fixed_main_cards_bag_inscription_and_hp() -> void:
	var built := BattleSimulation.create_hero()
	var setup: CombatantSetup = built["hero"]

	assert_eq(_names(setup), ["basic_attack", "basic_defense", "power_strike", "ignite", "three_colors"])
	assert_eq(setup.hp, 40)
	assert_eq(setup.bag_composition.count(ManaColor.RED), 3)
	assert_eq(setup.bag_composition.count(ManaColor.BLUE), 3)
	assert_eq(setup.bag_composition.count(ManaColor.YELLOW), 3)
	assert_eq(setup.bag_composition.size(), 9)
	assert_not_null(setup.inscription)


func test_uses_are_3_for_basic_2_for_common_and_1_for_rare() -> void:
	assert_eq(BattleSimulation.uses_of(CardCatalog.basic_attack), 3)
	assert_eq(BattleSimulation.uses_of(CardCatalog.power_strike), 2)
	assert_eq(BattleSimulation.uses_of(CardCatalog.slash), 2)
	assert_eq(BattleSimulation.uses_of(CardCatalog.three_colors), 1)
	assert_eq(BattleSimulation.uses_of(CardCatalog.tenjin), 1)


func test_the_rule_knows_the_side_cards_and_their_uses() -> void:
	var rule: UsageCountHandRule = BattleSimulation.create_hero()["rule"]

	assert_eq(rule.side_count(), 4)
	assert_eq(rule.remaining_uses(1), 3)
	assert_eq(rule.remaining_uses(5), 1)
	assert_eq(rule.remaining_uses(9), 1)


func test_a_battle_starts_with_the_simulation_hp_and_a_five_card_hand() -> void:
	var built := BattleSimulation.create_hero()
	var enemy := BattleSimulation.enemy()
	var session := BattleSession.create(built["hero"], enemy.setup, enemy.strategy, 99, built["rule"])

	assert_not_null(session)
	assert_eq(session.battle.enemy.hp, 75)
	assert_eq(session.battle.hero.playables.size(), 5)


func test_circulation_deck_has_ten_cards_in_the_fixed_order_with_two_wards() -> void:
	var built := BattleSimulation.create_circulation_hero(5)
	var rule: CirculationHandRule = built["rule"]
	var order: Array = rule.initial_hand().map(func(p: Playable) -> String: return (p as CardInstance).definition.id)
	order.append_array(rule.upcoming(5).map(func(p: Playable) -> String: return (p as CardInstance).definition.id))

	assert_eq(order, ["basic_attack", "basic_defense", "ignite", "slash", "ward", "three_colors", "power_strike", "ward", "amplify", "tenjin"])


func test_circulation_hand_is_three_or_five_and_enemy_bag_inscription_hp_match_the_count_version() -> void:
	for size in [3, 5]:
		var built := BattleSimulation.create_circulation_hero(size)
		var setup: CombatantSetup = built["hero"]
		assert_eq(setup.playables.size(), size)
		assert_eq(setup.hp, 40)
		assert_eq(setup.bag_composition.size(), 9)
		assert_not_null(setup.inscription)
	assert_true(BattleSimulation.create_circulation_hero(4).is_empty())
	assert_push_error_count(1)
