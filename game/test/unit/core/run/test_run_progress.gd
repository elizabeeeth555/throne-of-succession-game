extends GutTest
## マップの進行・戦闘結果の反映・ランの終了。

const R = preload("res://test/unit/core/run/run_test_support.gd")
const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")

const SEEDS: int = 100


## 王戦のマスに入った状態のラン。
func _at_king_battle() -> RunState:
	var run: RunState = R.start()
	while run.current == null or run.current.row != RunMap.KING_ROW:
		if run.phase != RunPhase.MAP:
			R.clear(run)
		R.move_next(run)
	return run


func test_starting_a_run_advancing_the_map_reflecting_battle_results_and_winning_the_king_battle_ends_in_victory() -> void:
	var run: RunState = R.start(3)
	var battles: int = 0

	while run.phase != RunPhase.ENDED:
		var node: MapNode = R.move_next(run)
		if node.is_battle():
			assert_eq(run.phase, RunPhase.BATTLE)
			battles += 1
		else:
			assert_eq(run.phase, RunPhase.EVENT)
		R.clear(run, 5)

	assert_eq(run.outcome, RunOutcome.VICTORY)
	assert_eq(run.defeated, battles)
	assert_eq(run.route.map(func(id: MapNodeId) -> int: return id.row), range(1, RunMap.KING_ROW + 1))
	assert_true(run.current.equals(MapNodeId.new(RunMap.KING_ROW, 0)))


func test_the_enemy_and_the_seed_are_fixed_and_recorded_when_a_node_is_entered() -> void:
	var run: RunState = R.start()

	R.move_next(run)

	assert_true(run.current.equals(R.id(1)))
	assert_true(run.current_encounter.node.equals(R.id(1)))
	assert_eq(run.current_encounter.enemy, R.SENTRY)
	assert_eq(run.last_normal_enemy, R.SENTRY)

	R.clear(run)
	R.move_next(run)

	assert_eq(run.phase, RunPhase.EVENT)
	assert_eq(run.current_encounter.enemy, "")


func test_the_same_seed_and_the_same_route_give_the_same_enemies_and_seeds() -> void:
	var a: RunState = R.start(11)
	var b: RunState = R.start(11)
	for i in 8:
		R.move_next(a, 1)
		R.move_next(b, 1)
		assert_true(a.current_encounter.equals(b.current_encounter))
		R.clear(a)
		R.clear(b)


func test_the_random_advances_with_every_entry_and_each_node_gets_a_different_seed() -> void:
	var run: RunState = R.start()
	var seeds: Dictionary = {}
	var states: Dictionary = {run.random_state.s0: true}

	for i in 5:
		R.move_next(run)
		seeds[run.current_encounter.seed_value] = true
		var state: RandomState = run.random_state
		states["%d/%d/%d/%d" % [state.s0, state.s1, state.s2, state.s3]] = true
		R.clear(run)

	assert_eq(seeds.size(), 5)
	assert_eq(states.size(), 6)


func test_normal_battle_enemies_come_from_the_sections_candidates_and_never_repeat_the_previous_normal_battles_enemy() -> void:
	var seen: Dictionary = {}
	for seed_value in range(1, SEEDS + 1):
		var run: RunState = R.start(seed_value)
		var previous: String = ""
		while run.phase != RunPhase.ENDED:
			var node: MapNode = R.move_next(run, seed_value % 3)
			if node.kind == MapNodeKind.NORMAL_BATTLE:
				var enemy: String = run.current_encounter.enemy
				var allowed: Array[String] = [R.SENTRY]
				if node.id.row != 1:
					allowed = R.encounters().normal_candidates(node.id.row)
				assert_true(allowed.has(enemy))
				assert_ne(enemy, previous)
				previous = enemy
				if not seen.has(node.id.row):
					seen[node.id.row] = {}
				seen[node.id.row][enemy] = true
			R.clear(run)

	# 01は衛兵固定、04は直前の衛兵を除くので呪術師、08・12は候補の中から複数の敵が出る。
	assert_eq(seen[1].keys(), [R.SENTRY])
	assert_eq(seen[4].keys(), [R.CASTER])
	assert_true(seen[8].size() > 1)
	assert_true(seen[12].size() > 1)


func test_entering_the_elite_battle_fights_the_enemy_decided_when_the_map_was_generated() -> void:
	var run: RunState = R.start(5)
	while run.current == null or run.current.row != 9:
		R.move_next(run)
		R.clear(run)

	var elite: MapNode = run.map.node_at(R.id(10, 0))
	assert_eq(run.move_to(elite.id, R.encounters()), "")

	assert_eq(run.phase, RunPhase.BATTLE)
	assert_eq(run.current_encounter.enemy, elite.enemy)


func test_it_cannot_go_to_a_node_not_connected_to_the_current_one_and_cannot_return_to_unchosen_branches_or_passed_nodes() -> void:
	var run: RunState = R.start()
	R.move_next(run)
	R.clear(run)
	assert_eq(run.move_to(R.id(2, 1), R.encounters()), "")
	R.clear(run)

	assert_ne(run.move_to(R.id(3, 0), R.encounters()), "")
	assert_ne(run.move_to(R.id(2, 2), R.encounters()), "")
	assert_ne(run.move_to(R.id(1, 0), R.encounters()), "")
	assert_ne(run.move_to(R.id(4, 1), R.encounters()), "")
	assert_true(run.current.equals(R.id(2, 1)))

	assert_eq(run.move_to(R.id(3, 1), R.encounters()), "")
	assert_true(run.current.equals(R.id(3, 1)))


func test_after_entering_a_node_it_cannot_go_to_the_next_until_finished_and_operations_not_fitting_the_phase_are_refused() -> void:
	var run: RunState = R.start()

	assert_ne(run.finish_event(), "")
	assert_ne(run.finish_battle_hp(40, 0), "")
	assert_null(run.create_hero_setup(R.resolve_card))
	assert_push_error_count(1)

	R.move_next(run)
	assert_ne(run.move_to(R.id(2, 0), R.encounters()), "")
	assert_ne(run.finish_event(), "")

	R.clear(run)
	R.move_next(run)
	assert_ne(run.move_to(R.id(3, 0), R.encounters()), "")
	assert_ne(run.finish_battle_hp(40, 0), "")
	assert_null(run.create_hero_setup(R.resolve_card))
	assert_push_error_count(2)


func test_winning_a_normal_battle_heals_2_hp_up_to_a_maximum_of_40() -> void:
	var run: RunState = R.start()
	R.move_next(run)
	assert_eq(run.finish_battle_hp(30, 0), "")

	assert_eq(run.hp, 32)
	assert_eq(run.defeated, 1)
	assert_eq(run.phase, RunPhase.REWARD)
	assert_eq(run.skip_reward(), "")
	assert_eq(run.phase, RunPhase.MAP)

	var full: RunState = R.start()
	R.move_next(full)
	full.finish_battle_hp(39, 0)
	assert_eq(full.hp, 40)


func test_winning_an_elite_battle_heals_2_hp() -> void:
	var run: RunState = R.start()
	while run.current == null or run.current.row != 9:
		R.move_next(run)
		R.clear(run)

	run.move_to(R.id(10, 0), R.encounters())
	run.finish_battle_hp(20, 0)

	assert_eq(run.hp, 22)
	assert_eq(run.phase, RunPhase.REWARD)


func test_winning_the_king_battle_ends_in_victory_without_healing() -> void:
	var run: RunState = _at_king_battle()
	var defeated_before: int = run.defeated

	run.finish_battle_hp(10, 0)

	assert_eq(run.outcome, RunOutcome.VICTORY)
	assert_eq(run.phase, RunPhase.ENDED)
	assert_eq(run.hp, 10)
	assert_eq(run.defeated, defeated_before + 1)


func test_if_the_heros_hp_is_0_it_ends_in_defeat_without_healing_or_adding_to_the_defeated_count() -> void:
	var run: RunState = R.start()
	R.move_next(run)

	run.finish_battle_hp(0, 5)

	assert_eq(run.outcome, RunOutcome.DEFEAT)
	assert_eq(run.phase, RunPhase.ENDED)
	assert_eq(run.hp, 0)
	assert_eq(run.defeated, 0)


func test_a_double_knockout_in_the_king_battle_ends_in_mutual_defeat() -> void:
	var run: RunState = _at_king_battle()
	var defeated_before: int = run.defeated

	run.finish_battle_hp(0, 0)

	assert_eq(run.outcome, RunOutcome.MUTUAL_DEFEAT)
	assert_eq(run.hp, 0)
	assert_eq(run.defeated, defeated_before)


func test_an_undecided_result_or_out_of_range_hp_is_not_reflected() -> void:
	var run: RunState = R.start()
	R.move_next(run)

	assert_ne(run.finish_battle_hp(10, 3), "")
	assert_ne(run.finish_battle_hp(-1, 0), "")
	assert_ne(run.finish_battle_hp(41, 0), "")
	assert_ne(run.finish_battle_hp(10, -1), "")
	assert_eq(run.phase, RunPhase.BATTLE)
	assert_eq(run.hp, 40)


func test_retiring_is_possible_in_any_phase_and_later_operations_are_refused(steps: int = use_parameters([0, 1, 2])) -> void:
	var run: RunState = R.start()
	for i in steps:
		if i > 0:
			R.clear(run)
		R.move_next(run)

	assert_eq(run.retire(), "")

	assert_eq(run.outcome, RunOutcome.RETIRED)
	assert_eq(run.phase, RunPhase.ENDED)
	assert_ne(run.retire(), "")
	assert_ne(run.add_play_time(RunState.TICKS_PER_SECOND), "")
	assert_ne(run.move_to(R.id(1, 0), R.encounters()), "")
	assert_ne(run.finish_battle_hp(40, 0), "")
	assert_ne(run.finish_event(), "")


func test_the_heros_setup_for_a_battle_has_the_current_hp_the_deck_order_and_the_permanent_bag_colors_with_draw_3_and_pool_2() -> void:
	var run: RunState = R.start(1, CardStyle.GUARD)
	R.move_next(run)
	run.finish_battle_hp(25, 0)
	run.skip_reward()
	R.move_next(run)
	R.clear(run)
	while run.phase != RunPhase.BATTLE:
		R.move_next(run)
		if run.phase == RunPhase.EVENT:
			R.clear(run)

	var setup: CombatantSetup = run.create_hero_setup(R.resolve_card)

	assert_eq(setup.hp, 27)
	assert_eq(setup.playables.map(func(p: CardInstance) -> int: return p.id), run.deck.map(func(c: RunCard) -> int: return c.id))
	assert_eq(setup.playables.map(func(p: CardInstance) -> String: return p.definition.id), run.deck.map(func(c: RunCard) -> String: return c.card))
	assert_eq(setup.bag_composition, run.bag.map(func(m: PermanentMana) -> int: return m.color))
	assert_eq(setup.draw_count, 3)
	assert_eq(setup.max_pool_size, 2)


func test_a_card_without_a_definition_cannot_make_the_setup() -> void:
	var run: RunState = R.start()
	R.move_next(run)

	assert_null(run.create_hero_setup(func(_card: String) -> CardDefinition: return null))
	assert_push_error_count(1)


func test_the_result_is_reflected_from_a_decided_battle_and_the_battle_state_is_not_carried_into_the_permanent_bag_and_deck() -> void:
	var run: RunState = R.start()
	R.move_next(run)
	var bag: Array = run.bag.map(func(m: PermanentMana) -> String: return "%d/%d" % [m.id, m.color])
	var deck: Array = run.deck.map(func(c: RunCard) -> String: return "%d/%s" % [c.id, c.card])

	# 実際の英雄の条件で戦闘を始めて袋を引いてから、とどめの場面を組み立てて決着させる。
	var started: Battle = Battle.start(run.create_hero_setup(R.resolve_card), S.setup(), DeterministicRandom.from_seed(run.current_encounter.seed_value))
	assert_eq(started.hero.available_mana.size(), 3)
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hp": 18, "available": [ManaColor.RED]})
	builder.enemy = Builder.CombatantState.new({"hp": 6})
	var battle: Battle = builder.build()
	battle.play(PlayRequest.new(S.red1_damage6.key, [battle.hero.available_mana[0].id] as Array[int]))
	assert_true(battle.is_over())

	assert_eq(run.finish_battle(battle), "")

	assert_eq(run.hp, 20)
	assert_eq(run.bag.map(func(m: PermanentMana) -> String: return "%d/%d" % [m.id, m.color]), bag)
	assert_eq(run.deck.map(func(c: RunCard) -> String: return "%d/%s" % [c.id, c.card]), deck)
	assert_eq(run.phase, RunPhase.REWARD)


func test_an_undecided_battle_is_not_reflected() -> void:
	var run: RunState = R.start()
	R.move_next(run)
	var battle: Battle = Battle.start(run.create_hero_setup(R.resolve_card), S.setup(), DeterministicRandom.from_seed(1))

	assert_ne(run.finish_battle(battle), "")
	assert_eq(run.phase, RunPhase.BATTLE)


func test_play_time_accumulates_by_what_is_added_and_negative_time_is_refused() -> void:
	var run: RunState = R.start()

	assert_eq(run.add_play_time(90 * RunState.TICKS_PER_SECOND), "")
	assert_eq(run.add_play_time(30 * RunState.TICKS_PER_SECOND), "")

	assert_eq(run.play_time_ticks, 120 * RunState.TICKS_PER_SECOND)
	assert_ne(run.add_play_time(-RunState.TICKS_PER_SECOND), "")
	assert_eq(run.play_time_ticks, 120 * RunState.TICKS_PER_SECOND)
