extends GutTest
## マップの敵の候補表（初戦衛兵固定。序盤01〜04は衛兵／呪術師、中盤05〜08は全4種、終盤09〜13は呪術師／守衛／処刑人、エリート2種、初代王）。


## 期待値はSPECの文から独立に書く（名前で照合する）。
func _names(ids: Array[String]) -> Array:
	return ids.map(func(id: String) -> String: return EnemyRoster.name_of(id))


func test_the_candidate_table_follows_the_spec_appearance_conditions() -> void:
	var table: EncounterTable = EnemyRoster.encounters

	assert_eq(EnemyRoster.name_of(table.first_enemy), "煤刃の衛兵")
	assert_eq(_names(table.early), ["煤刃の衛兵", "褪彩の呪術師"])
	assert_eq(_names(table.middle), ["煤刃の衛兵", "褪彩の呪術師", "灰壁の守衛", "赤錆の処刑人"])
	assert_eq(_names(table.late), ["褪彩の呪術師", "灰壁の守衛", "赤錆の処刑人"])
	assert_eq(_names(table.elites), ["黒玻璃の近衛", "灰鐘の司祭"])
	assert_eq(EnemyRoster.name_of(table.king), "初代王")


func test_the_name_of_an_enemy_not_in_the_list_cannot_be_looked_up() -> void:
	assert_eq(EnemyRoster.name_of("unknown_enemy"), "")
	assert_push_error_count(1)


func test_an_enemy_with_a_battle_definition_fights_with_that_definition() -> void:
	var result: EnemyForBattle = EnemyCatalog.for_battle(EnemyRoster.SOOT_BLADE_SENTRY)

	assert_same(result.definition, EnemyCatalog.soot_blade_sentry)
	assert_false(result.is_substitute)
	assert_eq(result.definition.name, EnemyRoster.name_of(result.definition.id))


func test_an_id_without_a_battle_definition_fights_with_the_sentry_definition() -> void:
	assert_null(EnemyCatalog.find("unknown_enemy"))

	var result: EnemyForBattle = EnemyCatalog.for_battle("unknown_enemy")

	assert_same(result.definition, EnemyCatalog.soot_blade_sentry)
	assert_true(result.is_substitute)


func test_both_elites_have_battle_definitions_and_fight_as_themselves_without_substitution() -> void:
	for id in EnemyRoster.encounters.elites:
		var result: EnemyForBattle = EnemyCatalog.for_battle(id)

		assert_false(result.is_substitute, id)
		assert_same(result.definition, EnemyCatalog.find(id))
		assert_eq(result.definition.id, id)
		assert_eq(result.definition.name, EnemyRoster.name_of(id))


func test_every_normal_enemy_candidate_fights_as_itself_without_substitution() -> void:
	var table: EncounterTable = EnemyRoster.encounters
	var ids: Array[String] = [table.first_enemy]
	for candidates in [table.early, table.middle, table.late]:
		for id in candidates:
			if not ids.has(id):
				ids.append(id)

	assert_eq(ids.size(), 4)
	for id in ids:
		var result: EnemyForBattle = EnemyCatalog.for_battle(id)
		assert_false(result.is_substitute, id)
		assert_eq(result.definition.id, id)
		assert_eq(result.definition.name, EnemyRoster.name_of(id))


func test_the_king_has_a_battle_definition_and_fights_as_the_king_without_substitution() -> void:
	var result: EnemyForBattle = EnemyCatalog.for_battle(EnemyRoster.encounters.king)

	assert_false(result.is_substitute)
	assert_same(result.definition, EnemyCatalog.first_king)
	assert_eq(result.definition.name, "初代王")
	assert_eq(result.definition.name, EnemyRoster.name_of(result.definition.id))
	assert_eq(result.definition.setup.hp, 48)


func test_every_enemy_in_the_catalog_has_a_name_in_the_roster() -> void:
	for definition in EnemyCatalog.all():
		assert_eq(EnemyRoster.name_of(definition.id), definition.name)
