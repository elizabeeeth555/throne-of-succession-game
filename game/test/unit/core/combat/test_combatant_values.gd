extends GutTest
## 陣営ごとの抽選数・プール上限（英雄の通常抽選3個、プール最大2。敵の値は敵ごと）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


func _setup_with(draw_count: int, max_pool_size: int) -> CombatantSetup:
	return CombatantSetup.new(S.HP, S.hand(), S.STANDARD_BAG, draw_count, max_pool_size)


func test_each_side_draws_its_own_draw_count_at_turn_start() -> void:
	var random := S.ScriptedRandom.new()
	var battle: Battle = Battle.start(_setup_with(3, 2), _setup_with(1, 0), random)
	assert_eq(battle.hero.available_mana.size(), 3)
	assert_eq(battle.hero.draw_count, 3)
	assert_eq(battle.hero.max_pool_size, 2)

	battle.end_turn([])

	assert_eq(battle.enemy.available_mana.size(), 1)
	assert_eq(battle.enemy.draw_count, 1)
	assert_eq(battle.enemy.max_pool_size, 0)
	assert_eq(random.calls, 3 + 1)


func test_savable_count_is_up_to_each_sides_pool_limit() -> void:
	var battle: Battle = Battle.start(_setup_with(3, 2), _setup_with(2, 1), S.ScriptedRandom.new())
	var hero_saved: Array[int] = []
	hero_saved.assign(S.ids_of(battle.hero.available_mana.slice(0, 2)))
	battle.end_turn(hero_saved)
	var two: Array[int] = []
	two.assign(S.ids_of(battle.enemy.available_mana))
	var before: String = S.snapshot(battle)

	assert_ne(battle.end_turn(two), "")
	assert_eq(S.snapshot(battle), before)
	assert_eq(battle.end_turn([two[0]]), "")

	assert_eq(S.ids_of(battle.enemy.pool), [two[0]])
	assert_eq(battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.is_carried).size(), 2)


func test_side_with_pool_limit_zero_saves_nothing() -> void:
	var battle: Battle = Battle.start(S.setup(), _setup_with(1, 0), S.ScriptedRandom.new())
	battle.end_turn([])
	var drawn: int = battle.enemy.available_mana[0].id

	assert_ne(battle.end_turn([drawn]), "")
	battle.end_turn([])

	assert_true(battle.enemy.pool.is_empty())


func test_mid_state_cannot_hold_more_mana_than_the_sides_draw_count_and_pool_limit() -> void:
	# 手番の陣営の当ターン抽選分は抽選数まで、持ち越し分と相手のプールはプール上限まで。
	var b1 := Builder.new()
	b1.enemy = Builder.CombatantState.new({"draw_count": 1, "max_pool_size": 0, "available": [ManaColor.RED, ManaColor.RED]})
	b1.active_side = Side.ENEMY
	assert_null(b1.build())
	var b2 := Builder.new()
	b2.enemy = Builder.CombatantState.new({"draw_count": 1, "max_pool_size": 0, "carried": [ManaColor.RED]})
	b2.active_side = Side.ENEMY
	assert_null(b2.build())
	var b3 := Builder.new()
	b3.enemy = Builder.CombatantState.new({"draw_count": 1, "max_pool_size": 0, "pool": [ManaColor.RED]})
	assert_null(b3.build())
	assert_push_error_count(3)

	var b4 := Builder.new()
	b4.enemy = Builder.CombatantState.new({"draw_count": 2, "max_pool_size": 1, "available": [ManaColor.RED, ManaColor.RED], "carried": [ManaColor.BLUE]})
	b4.active_side = Side.ENEMY
	assert_eq(b4.build().enemy.available_mana.size(), 3)
