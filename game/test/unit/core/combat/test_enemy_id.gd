extends GutTest
## 敵のID（固有行動のIDの前半。表示名とは別の不変の値）。


func test_enemy_id_has_the_same_format_as_card_id(value: String = use_parameters(["soot_blade_sentry", "a1"])) -> void:
	assert_true(EnemyId.is_valid(value))


func test_strings_not_in_the_format_are_invalid(value: String = use_parameters(["", "Soot", "soot-blade", "soot_blade_sentry.strike", "煤刃の衛兵", "soot\n"])) -> void:
	assert_false(EnemyId.is_valid(value))


func test_whether_the_first_half_of_an_action_id_is_the_enemy_id(
		params = use_parameters([["soot_blade_sentry.strike", "soot_blade_sentry", true], ["soot_blade_sentry.strike", "soot_blade", false], ["soot_blade.sentry_strike", "soot_blade_sentry", false]])) -> void:
	assert_eq(EnemyActionId.belongs_to(params[0], params[1]), params[2])
