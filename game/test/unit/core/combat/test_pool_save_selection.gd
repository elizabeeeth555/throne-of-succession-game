extends GutTest
## 自ターン終了の保存候補（保存対象は未使用の当ターン抽選実マナのみ。0個なら省略、1〜2個なら自動選択、3個以上は初期未選択。
## 個別解除・再選択可、保存0〜2個で確定。前ターン持越は候補外）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


func _hero_turn(available: Array, carried: Array = [], max_pool_size: int = S.MAX_POOL_SIZE) -> Battle:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": available, "carried": carried, "max_pool_size": max_pool_size})
	return builder.build()


func test_candidates_are_only_this_turns_unused_draw_not_carried() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED, ManaColor.BLUE], [ManaColor.YELLOW])

	var selection: PoolSaveSelection = PoolSaveSelection.create(battle)

	var expected: Array = battle.hero.available_mana.filter(func(m: Mana) -> bool: return not m.is_carried).map(func(m: Mana) -> int: return m.id)
	assert_eq(S.ids_of(selection.candidates), expected)
	assert_eq(selection.max_count, S.MAX_POOL_SIZE)


func test_no_need_to_choose_without_candidates() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED])
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	var selection: PoolSaveSelection = PoolSaveSelection.create(battle)

	assert_false(selection.is_needed())
	assert_true(selection.candidates.is_empty())
	assert_true(selection.selected().is_empty())


func test_no_need_to_choose_when_the_pool_limit_is_0_even_with_candidates() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED], [], 0)

	var selection: PoolSaveSelection = PoolSaveSelection.create(battle)

	assert_false(selection.is_needed())
	assert_true(selection.selected().is_empty())


func test_with_candidates_up_to_the_pool_limit_everything_starts_selected(count: int = use_parameters([1, 2])) -> void:
	var colors: Array = []
	for i in count:
		colors.append(ManaColor.RED)
	var battle: Battle = _hero_turn(colors)

	var selection: PoolSaveSelection = PoolSaveSelection.create(battle)

	assert_true(selection.is_needed())
	assert_eq(selection.selected(), S.ids_of(selection.candidates))


func test_with_candidates_over_the_pool_limit_it_starts_unselected() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW])

	var selection: PoolSaveSelection = PoolSaveSelection.create(battle)

	assert_true(selection.is_needed())
	assert_eq(selection.candidates.size(), 3)
	assert_true(selection.selected().is_empty())


func test_it_can_select_up_to_the_limit_and_rejects_selection_beyond_it() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW])
	var ids: Array = S.ids_of(battle.hero.available_mana)
	var selection: PoolSaveSelection = PoolSaveSelection.create(battle)

	assert_true(selection.toggle(ids[2]))
	assert_true(selection.toggle(ids[0]))
	assert_false(selection.toggle(ids[1]))

	# 選んだものは候補の並び順で返す。
	assert_eq(selection.selected(), [ids[0], ids[2]] as Array[int])


func test_toggling_a_selected_one_deselects_it_and_another_can_be_chosen() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED, ManaColor.BLUE])
	var ids: Array = S.ids_of(battle.hero.available_mana)
	var selection: PoolSaveSelection = PoolSaveSelection.create(battle)

	assert_true(selection.toggle(ids[0]))

	assert_eq(selection.selected(), [ids[1]] as Array[int])
	assert_true(selection.toggle(ids[0]))
	assert_eq(selection.selected(), [ids[0], ids[1]] as Array[int])


func test_mana_not_among_the_candidates_cannot_be_selected() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED], [ManaColor.BLUE])
	var carried_id: int = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.is_carried)[0].id
	var selection: PoolSaveSelection = PoolSaveSelection.create(battle)

	assert_false(selection.toggle(carried_id))
	assert_false(selection.toggle(999))
	assert_push_error_count(2)


func test_the_turn_can_be_ended_with_the_selection_as_is() -> void:
	var battle: Battle = _hero_turn([ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW])
	var ids: Array = S.ids_of(battle.hero.available_mana)
	var selection: PoolSaveSelection = PoolSaveSelection.create(battle)
	selection.toggle(ids[1])
	selection.toggle(ids[2])

	assert_eq(battle.end_turn(selection.selected()), "")

	assert_eq(S.ids_of(battle.hero.pool), [ids[1], ids[2]])


func test_on_the_enemys_turn_the_enemys_draw_and_pool_limit_are_used() -> void:
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"available": [ManaColor.RED, ManaColor.BLUE], "max_pool_size": 1})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	var selection: PoolSaveSelection = PoolSaveSelection.create(battle)

	assert_eq(S.ids_of(selection.candidates), S.ids_of(battle.enemy.available_mana))
	assert_eq(selection.max_count, 1)
	assert_true(selection.selected().is_empty())


func test_it_cannot_be_created_after_the_decision() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED, ManaColor.BLUE]})
	builder.enemy = Builder.CombatantState.new({"hp": 6})
	var battle: Battle = builder.build()
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_null(PoolSaveSelection.create(battle))
	assert_push_error_count(1)
