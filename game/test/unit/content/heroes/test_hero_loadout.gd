extends GutTest
## 英雄の初期構成（共通カード4枚＋流派固有1枚。初期刻印：力＝同調（赤）＋即時通常ダメージ1、護＝同調（青）＋バリア1、
## 技＝同調（黄）＋次カードの正のダメージ／バリア1加算。英雄は固定5枚を常時保持、通常抽選3個、プール最大2）。

const T = preload("res://test/unit/content/content_test_support.gd")
const R = preload("res://test/unit/core/run/run_test_support.gd")

# 期待値はSPECの文から独立に書く。[流派, 流派のカード, 刻印の色, 刻印の効果]
var _styles: Array = [
	[CardStyle.POWER, "power_strike", ManaColor.RED, "starter_damage"],
	[CardStyle.GUARD, "parry", ManaColor.BLUE, "starter_barrier"],
	[CardStyle.TECHNIQUE, "branch_art", ManaColor.YELLOW, "starter_next_card_bonus"],
]


func test_the_starter_deck_is_four_common_cards_and_one_style_card_and_the_inscription_is_attunement_and_the_style_effect() -> void:
	for case in _styles:
		var kit: StarterKit = HeroLoadout.kit(case[0])

		assert_eq(kit.deck, ["basic_attack", "basic_attack", "basic_defense", "basic_support", case[1]])
		assert_true(kit.inscription.equals(Inscription.new("attunement", case[2], case[3])), "style %d" % case[0])


func test_every_card_of_the_starter_decks_is_in_the_catalog() -> void:
	for case in _styles:
		for id in HeroLoadout.kit(case[0]).deck:
			assert_true(CardCatalog.contains(id), id)


func test_common_cannot_be_chosen_as_a_style() -> void:
	assert_null(HeroLoadout.kit(CardStyle.COMMON))
	assert_null(HeroLoadout.kit(99))
	assert_push_error_count(2)


func test_three_candidates_can_be_made_from_the_name_and_appearance_source() -> void:
	var selection: HeroSelection = HeroSelection.generate(HeroLoadout.looks, 1)

	assert_eq(selection.candidates.map(func(c: Hero) -> int: return c.style), [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE])
	for candidate in selection.candidates:
		assert_true(HeroLoadout.looks.names.has(candidate.name))
		assert_true(HeroLoadout.looks.appearances.has(candidate.appearance))


func test_the_hero_conditions_made_from_the_runs_initial_setup_follow_the_spec() -> void:
	var setup: CombatantSetup = T.hero_setup(CardStyle.POWER)
	var ids: Array = []
	var instance_ids: Array = []
	for playable in setup.playables:
		var card := playable as CardInstance
		ids.append(card.definition.id)
		instance_ids.append(card.id)
		assert_false(card.is_upgraded)
	var bag: Array = setup.bag_composition.duplicate()
	bag.sort()

	assert_eq(setup.hp, 40)
	assert_eq(ids, ["basic_attack", "basic_attack", "basic_defense", "basic_support", "power_strike"])
	assert_eq(instance_ids, [1, 2, 3, 4, 5])
	assert_eq(bag, [ManaColor.RED, ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE, ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW])
	assert_eq(setup.draw_count, 3)
	assert_eq(setup.max_pool_size, 2)


func test_a_battle_can_be_started_from_the_initial_setup_and_the_hero_draws_three_first() -> void:
	for case in _styles:
		var battle := Battle.start(T.hero_setup(case[0]), EnemyCatalog.soot_blade_sentry.setup, DeterministicRandom.from_seed(1))

		assert_eq(battle.active_side, Side.HERO)
		assert_eq(battle.hero.available_mana.size(), 3)
		assert_eq(battle.hero.playables.size(), 5)


func test_the_hero_conditions_of_the_second_battle_start_from_the_runs_current_hp() -> void:
	var run: RunState = RunState.start(Hero.create(CardStyle.POWER, "テストの英雄", "test_portrait"), HeroLoadout.kit(CardStyle.POWER), EnemyRoster.encounters, 1)
	R.move_next(run)
	R.clear(run, 15)
	while run.phase != RunPhase.BATTLE:
		var next: Array[MapNode] = run.choices
		assert_eq(run.move_to(next[0].id, EnemyRoster.encounters), "")
		if run.phase == RunPhase.EVENT:
			R.clear(run)

	var setup: CombatantSetup = run.create_hero_setup(CardCatalog.get_definition)

	assert_eq(setup.hp, 27)
	assert_eq(setup.bag_composition, run.bag.map(func(m: PermanentMana) -> int: return m.color))
