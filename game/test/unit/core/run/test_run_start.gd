extends GutTest
## ランの開始と初期構成。

const R = preload("res://test/unit/core/run/run_test_support.gd")


func test_at_the_start_hp_is_40_gold_0_the_deck_is_4_common_cards_and_a_style_card_and_the_reserve_is_empty(
		params = use_parameters([[CardStyle.POWER, "power_strike"], [CardStyle.GUARD, "parry"], [CardStyle.TECHNIQUE, "branch_art"]])) -> void:
	var style: int = params[0]
	var run: RunState = R.start(1, style)

	assert_eq(run.hp, 40)
	assert_eq(run.gold, 0)
	assert_eq(run.deck.map(func(c: RunCard) -> String: return c.card), ["basic_attack", "basic_attack", "basic_defense", "basic_support", params[1]])
	assert_eq(run.deck.map(func(c: RunCard) -> int: return c.id), [1, 2, 3, 4, 5])
	for card in run.deck:
		assert_false(card.is_upgraded)
	assert_true(run.reserve.is_empty())
	assert_eq(run.hero.style, style)
	assert_true(run.inscription.equals(R.kit(style).inscription))


func test_the_starting_permanent_bag_is_3_red_3_blue_3_yellow_with_distinct_ids() -> void:
	var run: RunState = R.start()

	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		assert_eq(run.bag.filter(func(m: PermanentMana) -> bool: return m.color == color).size(), 3)
	var ids: Dictionary = {}
	for mana in run.bag:
		ids[mana.id] = true
	assert_eq(ids.size(), 9)


func test_at_the_start_it_is_the_map_phase_in_no_node_yet_with_defeated_and_play_time_0() -> void:
	var run: RunState = R.start()

	assert_eq(run.phase, RunPhase.MAP)
	assert_null(run.current)
	assert_null(run.current_encounter)
	assert_true(run.route.is_empty())
	assert_null(run.outcome)
	assert_eq(run.defeated, 0)
	assert_eq(run.play_time_ticks, 0)


func test_the_same_seed_gives_the_same_map_and_random_state_and_a_different_seed_changes_the_random_state() -> void:
	var a: RunState = R.start(7)
	var b: RunState = R.start(7)
	var c: RunState = R.start(8)

	assert_eq(R.node_keys(a.map.nodes), R.node_keys(b.map.nodes))
	assert_eq(a.map.nodes.map(func(n: MapNode) -> int: return n.kind), b.map.nodes.map(func(n: MapNode) -> int: return n.kind))
	assert_true(a.random_state.equals(b.random_state))
	assert_false(a.random_state.equals(c.random_state))


func test_the_hero_style_is_one_of_power_guard_technique_and_a_name_and_looks_are_needed() -> void:
	assert_null(Hero.create(CardStyle.COMMON, "名前", "portrait"))
	assert_null(Hero.create(CardStyle.POWER, " ", "portrait"))
	assert_null(Hero.create(CardStyle.POWER, "名前", ""))
	assert_push_error_count(3)
	assert_not_null(Hero.create(CardStyle.GUARD, "名前", "portrait"))


func test_the_starter_deck_is_5_cards_and_needs_the_inscription_ids() -> void:
	var inscription: Inscription = R.kit().inscription
	var deck: Array[String] = R.kit().deck.duplicate()

	assert_null(StarterKit.create(deck.slice(0, 4), inscription))
	var six: Array[String] = deck.duplicate()
	six.append("basic_attack")
	assert_null(StarterKit.create(six, inscription))
	var with_empty: Array[String] = deck.slice(0, 4)
	with_empty.append("")
	assert_null(StarterKit.create(with_empty, inscription))
	assert_null(StarterKit.create(deck, Inscription.new(inscription.condition, inscription.condition_color, "")))
	assert_push_error_count(4)
	assert_not_null(StarterKit.create(deck, inscription))


func test_the_enemy_candidates_need_2_or_more_normal_enemies_per_section_without_duplicates_and_1_or_more_elites() -> void:
	var two: Array[String] = [R.SENTRY, R.CASTER]
	var one: Array[String] = [R.SENTRY]
	var dup: Array[String] = [R.CASTER, R.CASTER]
	var elites: Array[String] = [R.ELITE_A]
	var none: Array[String] = []

	assert_null(EncounterTable.create(R.SENTRY, one, two, two, elites, R.KING))
	assert_null(EncounterTable.create(R.SENTRY, two, dup, two, elites, R.KING))
	assert_null(EncounterTable.create(R.SENTRY, two, two, two, none, R.KING))
	assert_null(EncounterTable.create("", two, two, two, elites, R.KING))
	assert_null(EncounterTable.create(R.SENTRY, two, two, two, elites, ""))
	assert_push_error_count(5)
	assert_not_null(EncounterTable.create(R.SENTRY, two, two, two, elites, R.KING))


func test_the_collections_the_run_exposes_cannot_be_changed_from_outside() -> void:
	var run: RunState = R.start()

	assert_true(run.deck.is_read_only())
	assert_true(run.reserve.is_read_only())
	assert_true(run.bag.is_read_only())
	assert_true(run.route.is_read_only())
	assert_true(run.map.nodes.is_read_only())
	assert_true(R.kit().deck.is_read_only())
