extends GutTest
## マナ工房（M4-MANA-001）：1訪問1回の無料改造（追加／強化）、再強化不可、次戦への反映、保存・復元。

const R = preload("res://test/unit/core/run/run_test_support.gd")


func _at_workshop(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	while true:
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == MapNodeKind.MANA_WORKSHOP:
				node = candidate
		R.move_next(run, node.id.lane)
		if node.kind == MapNodeKind.MANA_WORKSHOP:
			return run
		R.clear(run)
	return run


func test_the_workshop_is_recognised_only_on_its_node() -> void:
	var run := _at_workshop()
	assert_true(run.is_mana_workshop())
	assert_true(run.can_enhance_mana())
	assert_false(R.start().is_mana_workshop())


func test_adding_a_mana_grows_the_bag_with_a_new_id_and_returns_to_the_map() -> void:
	var run := _at_workshop()
	var before: int = run.bag.size()
	assert_eq(run.workshop_add_mana(ManaColor.BLUE), "")
	assert_eq(run.bag.size(), before + 1)
	assert_eq(run.bag[-1].color, ManaColor.BLUE)
	assert_eq(run.bag[-1].enhancement, ManaEnhancement.NONE)
	assert_eq(run.bag[-1].id, before + 1)
	assert_eq(run.phase, RunPhase.MAP)


func test_only_red_blue_yellow_can_be_added() -> void:
	var run := _at_workshop()
	for color in [ManaColor.WHITE, ManaColor.BOMB, 99]:
		assert_ne(run.workshop_add_mana(color), "")
	assert_eq(run.bag.size(), 9)
	assert_true(run.is_mana_workshop())


func test_enhancing_changes_only_that_mana() -> void:
	var run := _at_workshop()
	var target: PermanentMana = run.bag[4]
	assert_eq(run.workshop_enhance_mana(target.id, ManaEnhancement.DEFENSE), "")
	assert_eq(run.bag.size(), 9)
	for mana in run.bag:
		if mana.id == target.id:
			assert_eq(mana.enhancement, ManaEnhancement.DEFENSE)
			assert_eq(mana.color, target.color)
		else:
			assert_eq(mana.enhancement, ManaEnhancement.NONE)
	assert_eq(run.phase, RunPhase.MAP)


func test_invalid_enhancements_change_nothing() -> void:
	var run := _at_workshop()
	assert_ne(run.workshop_enhance_mana(999, ManaEnhancement.ATTACK), "")
	assert_ne(run.workshop_enhance_mana(run.bag[0].id, ManaEnhancement.NONE), "")
	assert_ne(run.workshop_enhance_mana(run.bag[0].id, 7), "")
	assert_true(run.is_mana_workshop())
	assert_true(run.bag.all(func(m: PermanentMana) -> bool: return m.enhancement == ManaEnhancement.NONE))


func test_no_target_means_enhancing_is_unavailable() -> void:
	var run := _at_workshop()
	for i in run.bag.size():
		run._bag[i] = PermanentMana.new(run.bag[i].id, run.bag[i].color, ManaEnhancement.ATTACK)
	assert_false(run.can_enhance_mana())
	assert_ne(run.workshop_enhance_mana(run.bag[0].id, ManaEnhancement.DEFENSE), "")
	assert_eq(run.workshop_add_mana(ManaColor.RED), "")


func test_one_free_change_per_visit() -> void:
	var run := _at_workshop()
	assert_eq(run.workshop_add_mana(ManaColor.RED), "")
	assert_ne(run.workshop_add_mana(ManaColor.RED), "")
	assert_ne(run.workshop_enhance_mana(run.bag[0].id, ManaEnhancement.ATTACK), "")
	assert_eq(run.bag.size(), 10)


func test_the_change_applies_from_the_next_battle() -> void:
	var run := _at_workshop()
	run.workshop_add_mana(ManaColor.YELLOW)
	while run.phase != RunPhase.BATTLE:
		if run.phase == RunPhase.MAP:
			R.move_next(run)
		else:
			R.clear(run)
	var setup: CombatantSetup = run.create_hero_setup(R.resolve_card)
	assert_eq(setup.bag_composition.size(), 10)


func test_the_enhanced_bag_reaches_the_next_battle_and_survives_save() -> void:
	var run := _at_workshop()
	var id: int = run.bag[1].id
	assert_eq(run.workshop_enhance_mana(id, ManaEnhancement.ATTACK), "")
	var tokens: Array[int] = []
	for mana in run.bag:
		tokens.append(mana.token())
	assert_eq(BagToken.enhancement(tokens[1]), ManaEnhancement.ATTACK)
	var loaded: RunSaveLoad = RunSave.read(RunSave.write(run), R.save_content())
	assert_eq(loaded.status, RunSaveStatus.LOADED, loaded.problem)
	assert_eq(loaded.run.bag.size(), run.bag.size())
	for i in run.bag.size():
		assert_true(loaded.run.bag[i].equals(run.bag[i]))


func test_added_mana_survives_save() -> void:
	var run := _at_workshop()
	run.workshop_add_mana(ManaColor.BLUE)
	var loaded: RunSaveLoad = RunSave.read(RunSave.write(run), R.save_content())
	assert_eq(loaded.status, RunSaveStatus.LOADED, loaded.problem)
	assert_eq(loaded.run.bag.size(), 10)
	assert_true(loaded.run.bag[-1].equals(run.bag[-1]))
