extends GutTest
## 英雄選択（力・護・技各1候補の英雄（名前・容姿をランダム決定）を生成して固定、選択変更で再抽選しない、
## 同一候補を再クリックで解除・別候補で選択変更、未選択時は冒険開始不可）。

const R = preload("res://test/unit/core/run/run_test_support.gd")

const SEEDS: int = 200

var looks: HeroLooks = HeroLooks.create(["甲", "乙", "丙", "丁", "戊"] as Array[String], ["look_1", "look_2", "look_3", "look_4"] as Array[String])


func _texts(heroes: Array[Hero]) -> Array:
	return heroes.map(func(h: Hero) -> String: return "%d/%s/%s" % [h.style, h.name, h.appearance])


func _distinct(values: Array) -> Array:
	var seen: Dictionary = {}
	for value in values:
		seen[value] = true
	var result: Array = seen.keys()
	result.sort()
	return result


func test_candidates_are_one_each_of_power_guard_technique_and_names_and_looks_are_drawn_without_duplicates() -> void:
	for seed_value in range(1, SEEDS + 1):
		var candidates: Array[Hero] = HeroSelection.generate(looks, seed_value).candidates

		assert_eq(candidates.map(func(c: Hero) -> int: return c.style), [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE])
		for candidate in candidates:
			assert_true(looks.names.has(candidate.name))
			assert_true(looks.appearances.has(candidate.appearance))
		assert_eq(_distinct(candidates.map(func(c: Hero) -> String: return c.name)).size(), 3)
		assert_eq(_distinct(candidates.map(func(c: Hero) -> String: return c.appearance)).size(), 3)


func test_the_same_seed_gives_the_same_candidates() -> void:
	assert_eq(_texts(HeroSelection.generate(looks, 42).candidates), _texts(HeroSelection.generate(looks, 42).candidates))


func test_names_and_looks_vary_with_the_seed_and_every_value_can_be_chosen() -> void:
	var candidates: Array[Hero] = []
	for seed_value in range(1, SEEDS + 1):
		candidates.append_array(HeroSelection.generate(looks, seed_value).candidates)

	var names: Array = _distinct(candidates.map(func(c: Hero) -> String: return c.name))
	var appearances: Array = _distinct(candidates.map(func(c: Hero) -> String: return c.appearance))
	var expected_names: Array = looks.names.duplicate()
	expected_names.sort()
	var expected_appearances: Array = looks.appearances.duplicate()
	expected_appearances.sort()
	assert_eq(names, expected_names)
	assert_eq(appearances, expected_appearances)
	for style in HeroSelection.STYLES:
		var of_style: Array = candidates.filter(func(c: Hero) -> bool: return c.style == style).map(func(c: Hero) -> String: return c.name)
		assert_true(_distinct(of_style).size() > 1)


func test_it_starts_unselected_and_cannot_be_confirmed() -> void:
	var selection: HeroSelection = HeroSelection.generate(looks, 1)

	assert_null(selection.selected)
	assert_false(selection.can_confirm())
	assert_null(selection.confirm())
	assert_push_error_count(1)


func test_choosing_a_candidate_allows_confirming_and_confirming_returns_that_candidate() -> void:
	var selection: HeroSelection = HeroSelection.generate(looks, 1)

	assert_true(selection.toggle(CardStyle.GUARD))

	assert_same(selection.selected, selection.candidates[1])
	assert_true(selection.can_confirm())
	assert_same(selection.confirm(), selection.candidates[1])


func test_choosing_the_same_candidate_again_deselects_it_and_it_cannot_be_confirmed() -> void:
	var selection: HeroSelection = HeroSelection.generate(looks, 1)
	selection.toggle(CardStyle.POWER)

	selection.toggle(CardStyle.POWER)

	assert_null(selection.selected)
	assert_false(selection.can_confirm())
	assert_null(selection.confirm())
	assert_push_error_count(1)


func test_choosing_another_candidate_moves_the_selection() -> void:
	var selection: HeroSelection = HeroSelection.generate(looks, 1)
	selection.toggle(CardStyle.POWER)

	selection.toggle(CardStyle.TECHNIQUE)

	assert_same(selection.selected, selection.candidates[2])


func test_changing_the_selection_does_not_redraw_the_names_and_looks() -> void:
	var selection: HeroSelection = HeroSelection.generate(looks, 9)
	var before: Array = _texts(selection.candidates)

	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.GUARD, CardStyle.TECHNIQUE, CardStyle.POWER, CardStyle.POWER]:
		selection.toggle(style)
		assert_eq(_texts(selection.candidates), before)


func test_common_or_undefined_styles_cannot_be_chosen_and_the_selection_does_not_change() -> void:
	var selection: HeroSelection = HeroSelection.generate(looks, 1)
	selection.toggle(CardStyle.GUARD)

	assert_false(selection.toggle(CardStyle.COMMON))
	assert_false(selection.toggle(99))

	assert_same(selection.selected, selection.candidates[1])
	assert_push_error_count(2)


func test_the_looks_need_as_many_distinct_values_as_candidates() -> void:
	assert_null(HeroLooks.create(["甲", "乙"] as Array[String], ["a", "b", "c"] as Array[String]))
	assert_null(HeroLooks.create(["甲", "乙", "丙"] as Array[String], ["a", "b"] as Array[String]))
	assert_null(HeroLooks.create(["甲", "乙", "乙"] as Array[String], ["a", "b", "c"] as Array[String]))
	assert_null(HeroLooks.create(["甲", "乙", "丙"] as Array[String], ["a", "b", " "] as Array[String]))
	assert_push_error_count(4)
	assert_not_null(HeroLooks.create(["甲", "乙", "丙"] as Array[String], ["a", "b", "c"] as Array[String]))


func test_the_looks_do_not_change_when_the_original_list_is_changed_after_creation() -> void:
	var names: Array[String] = ["甲", "乙", "丙"]
	var created: HeroLooks = HeroLooks.create(names, ["a", "b", "c"] as Array[String])

	names[0] = "変"

	assert_eq(created.names, ["甲", "乙", "丙"] as Array[String])


func test_the_confirmed_heros_name_and_looks_are_fixed_in_the_run_and_unchanged_when_restored_from_a_save(style: int = use_parameters([CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE])) -> void:
	var selection: HeroSelection = HeroSelection.generate(looks, 5)
	selection.toggle(style)
	var hero: Hero = selection.confirm()

	var run: RunState = RunState.start(hero, R.kit(style), R.encounters(), 11)
	var result: RunSaveLoad = RunSave.read(RunSave.write(run), R.save_content())

	assert_eq(result.status, RunSaveStatus.LOADED)
	assert_true(run.hero.equals(hero))
	assert_true(result.run.hero.equals(hero))
	assert_eq(result.run.hero.name, hero.name)
	assert_eq(result.run.hero.appearance, hero.appearance)
