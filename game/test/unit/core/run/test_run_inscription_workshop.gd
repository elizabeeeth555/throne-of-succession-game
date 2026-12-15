extends GutTest
## 刻印工房（M4-INS-002）：条件候補（低・中・高から各1、現条件除外）、条件確定は戻れない、同調の色、効果2候補（重複なし・現効果除外・区分比率）、必ず交換、次戦への反映。

const R = preload("res://test/unit/core/run/run_test_support.gd")

const LOW: Array[String] = ["modulation", "attack_defense", "groundwork"]
const MID: Array[String] = ["attunement", "ensemble", "exhaust", "chain_slash"]
const HIGH: Array[String] = ["tricolor", "full_power", "charge", "iron_wall"]
const BASIC: Array[String] = ["pursuit", "protection", "empower", "shatter"]
const TACTICAL: Array[String] = ["recolor", "pierce", "restrain"]
const STRONG: Array[String] = ["reflux", "extract", "smash"]


func _pool() -> InscriptionPool:
	return InscriptionPool.create([LOW, MID, HIGH], [BASIC, TACTICAL, STRONG], ["attunement"] as Array[String])


func _at_workshop(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	while true:
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == MapNodeKind.INSCRIPTION_WORKSHOP:
				node = candidate
		R.move_next(run, node.id.lane)
		if node.kind == MapNodeKind.INSCRIPTION_WORKSHOP:
			return run
		R.clear(run)
	return run


func _begun(seed_value: int = 1) -> RunState:
	var run := _at_workshop(seed_value)
	assert_eq(run.begin_inscription_workshop(_pool()), "")
	return run


func _category(effect: String) -> int:
	return 0 if BASIC.has(effect) else (1 if TACTICAL.has(effect) else 2)


func test_the_workshop_is_recognised_only_on_its_node() -> void:
	assert_true(_at_workshop().is_inscription_workshop())
	assert_false(R.start().is_inscription_workshop())
	assert_ne(R.start().begin_inscription_workshop(_pool()), "")


func test_one_condition_per_difficulty_and_never_the_current_one() -> void:
	for seed_value in range(1, 40):
		var run := _begun(seed_value)
		var c: Array[String] = run.inscription_offer.conditions
		assert_eq(c.size(), 3)
		assert_true(LOW.has(c[0]) and MID.has(c[1]) and HIGH.has(c[2]), "%s" % [c])
		assert_ne(c[1], "attunement", "現条件の同調は候補にならない")


func test_candidates_are_fixed_once_drawn() -> void:
	var run := _begun()
	var before: Array[String] = run.inscription_offer.conditions.duplicate()
	var state: RandomState = run.random_state
	assert_eq(run.begin_inscription_workshop(_pool()), "")
	assert_eq(run.inscription_offer.conditions, before)
	assert_eq(run.random_state.s0, state.s0)


func test_a_new_condition_moves_to_the_effect_stage_and_cannot_be_chosen_again() -> void:
	var run := _begun()
	var condition: String = run.inscription_offer.conditions[0]
	assert_eq(run.choose_inscription_condition(_pool(), condition), "")
	assert_eq(run.inscription_offer.stage, InscriptionOffer.Stage.EFFECT)
	assert_eq(run.inscription_offer.condition, condition)
	assert_eq(run.inscription_offer.effects.size(), 2)
	assert_ne(run.choose_inscription_condition(_pool(), run.inscription_offer.conditions[1]), "")
	assert_eq(run.inscription_offer.condition, condition)
	assert_true(run.inscription.equals(R.kit().inscription), "効果を確定するまで刻印は変わらない")


func test_a_condition_outside_the_candidates_is_rejected_without_changes() -> void:
	var run := _begun()
	var state: RandomState = run.random_state
	assert_ne(run.choose_inscription_condition(_pool(), "nonexistent"), "")
	var not_offered: String = "iron_wall" if run.inscription_offer.conditions[2] != "iron_wall" else "charge"
	assert_ne(run.choose_inscription_condition(_pool(), not_offered), "")
	assert_eq(run.inscription_offer.stage, InscriptionOffer.Stage.CONDITION)
	assert_eq(run.random_state.s0, state.s0)


func test_a_new_attunement_needs_a_colour_and_others_must_not_have_one() -> void:
	var run := _begun()
	var low: String = run.inscription_offer.conditions[0]
	assert_ne(run.choose_inscription_condition(_pool(), low, ManaColor.RED), "")
	assert_eq(run.choose_inscription_condition(_pool(), low), "")
	# 現条件が同調だと同調は新選択にならない。現条件を別の中難度にして、同調が候補に出る種を探す。
	var attune: Array = []
	for seed_value in range(1, 80):
		var r := _at_workshop(seed_value)
		r.inscription = Inscription.new("ensemble", null, "pursuit")
		r.begin_inscription_workshop(_pool())
		if r.inscription_offer.conditions[1] == "attunement":
			attune.append(r)
	assert_gt(attune.size(), 0)
	var r: RunState = attune[0]
	assert_ne(r.choose_inscription_condition(_pool(), "attunement"), "")
	assert_ne(r.choose_inscription_condition(_pool(), "attunement", ManaColor.WHITE), "")
	assert_ne(r.choose_inscription_condition(_pool(), "attunement", 99), "")
	assert_eq(r.inscription_offer.stage, InscriptionOffer.Stage.CONDITION)
	assert_eq(r.choose_inscription_condition(_pool(), "attunement", ManaColor.YELLOW), "")
	assert_eq(r.inscription_offer.condition_color, ManaColor.YELLOW)


func test_keeping_the_condition_keeps_or_adjusts_the_colour() -> void:
	var run := _begun()
	assert_eq(run.choose_inscription_condition(_pool(), "attunement"), "")
	assert_eq(run.inscription_offer.condition_color, ManaColor.RED)
	var adjusted := _begun()
	assert_eq(adjusted.choose_inscription_condition(_pool(), "attunement", ManaColor.BLUE), "")
	assert_eq(adjusted.inscription_offer.condition_color, ManaColor.BLUE)
	var bad := _begun()
	assert_ne(bad.choose_inscription_condition(_pool(), "attunement", ManaColor.BOMB), "")


func test_keeping_a_colourless_condition_cannot_take_a_colour() -> void:
	var run := _at_workshop()
	run.inscription = Inscription.new("ensemble", null, "pursuit")
	run.begin_inscription_workshop(_pool())
	assert_ne(run.choose_inscription_condition(_pool(), "ensemble", ManaColor.RED), "")
	assert_eq(run.choose_inscription_condition(_pool(), "ensemble"), "")
	assert_null(run.inscription_offer.condition_color)


func test_two_distinct_effects_never_the_current_one() -> void:
	for seed_value in range(1, 60):
		var run := _begun(seed_value)
		run.inscription = Inscription.new("attunement", ManaColor.RED, "pursuit")
		run.choose_inscription_condition(_pool(), run.inscription_offer.conditions[seed_value % 3])
		var e: Array[String] = run.inscription_offer.effects
		assert_ne(e[0], e[1])
		assert_false(e.has("pursuit"))


func test_the_starter_effect_is_not_in_the_pool_so_nothing_is_excluded() -> void:
	var run := _begun()
	run.choose_inscription_condition(_pool(), "attunement")
	for effect in run.inscription_offer.effects:
		assert_true(_pool().has_effect(effect))


func test_the_effect_categories_follow_the_difficulty_ratios() -> void:
	var expected: Array = [[70, 25, 5], [55, 30, 15], [35, 40, 25]]
	for t in 3:
		var counts: Array = [0, 0, 0]
		var total: int = 0
		for seed_value in range(1, 301):
			var run := _begun(seed_value)
			var condition: String = run.inscription_offer.conditions[t]
			run.choose_inscription_condition(_pool(), condition, ManaColor.RED if condition == "attunement" else null)
			for effect in run.inscription_offer.effects:
				counts[_category(effect)] += 1
				total += 1
		for c in 3:
			var percent: float = 100.0 * counts[c] / total
			# 候補の除外（現効果・1個目）で基本は少し減るので、広めの許容にして比率の向きを確かめる。
			assert_between(percent, expected[t][c] - 12.0, expected[t][c] + 12.0, "難度%d 区分%d：%.1f%%" % [t, c, percent])


func test_the_effect_is_always_replaced_by_one_candidate_and_returns_to_the_map() -> void:
	var run := _begun()
	run.choose_inscription_condition(_pool(), "attunement", ManaColor.YELLOW)
	var not_offered: String = ""
	for candidate in BASIC + TACTICAL + STRONG:
		if not run.inscription_offer.effects.has(candidate):
			not_offered = candidate
	assert_ne(run.choose_inscription_effect(not_offered), "", "候補にない効果は選べない")
	assert_ne(run.choose_inscription_effect("starter_damage"), "", "現効果の維持はできない")
	assert_eq(run.phase, RunPhase.EVENT)
	var effect: String = run.inscription_offer.effects[1]
	assert_eq(run.choose_inscription_effect(effect), "")
	assert_true(run.inscription.equals(Inscription.new("attunement", ManaColor.YELLOW, effect)))
	assert_eq(run.phase, RunPhase.MAP)
	assert_null(run.inscription_offer)
	assert_ne(run.choose_inscription_effect(effect), "", "1訪問1回")


func test_effects_cannot_be_chosen_before_the_condition() -> void:
	var run := _begun()
	assert_ne(run.choose_inscription_effect("pursuit"), "")
	assert_eq(run.phase, RunPhase.EVENT)


func test_leaving_the_node_drops_the_offer() -> void:
	var run := _begun()
	assert_eq(run.finish_event(), "")
	assert_null(run.inscription_offer)


func test_the_same_seed_gives_the_same_offer() -> void:
	var a := _begun(7)
	var b := _begun(7)
	a.choose_inscription_condition(_pool(), a.inscription_offer.conditions[2])
	b.choose_inscription_condition(_pool(), b.inscription_offer.conditions[2])
	assert_eq(a.inscription_offer.effects, b.inscription_offer.effects)
