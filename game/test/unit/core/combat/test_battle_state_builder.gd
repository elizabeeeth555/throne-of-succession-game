extends GutTest
## 途中の状態から戦闘を組み立てるテスト用のビルダーと、それが使う内部の組み立て。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


func test_it_starts_midway_through_the_specified_turn_without_drawing() -> void:
	var random := S.ScriptedRandom.new()
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hp": 12, "barrier": 3, "carried": [ManaColor.BLUE], "available": [ManaColor.RED, ManaColor.YELLOW], "used": [S.red2_damage14.id], "bag_contents": [ManaColor.YELLOW]})
	builder.enemy = Builder.CombatantState.new({"hp": 7, "barrier": 5, "pool": [ManaColor.RED]})
	builder.random = random
	var battle: Battle = builder.build()

	assert_eq(battle.active_side, Side.HERO)
	assert_eq([battle.hero.hp, battle.hero.barrier], [12, 3])
	assert_eq([battle.enemy.hp, battle.enemy.barrier], [7, 5])
	assert_eq(S.colors_of(battle.hero.available_mana), [ManaColor.BLUE, ManaColor.RED, ManaColor.YELLOW])
	assert_eq(battle.hero.available_mana.map(func(m: Mana) -> bool: return m.is_carried), [true, false, false])
	assert_true(battle.hero.is_used(S.red2_damage14.id))
	assert_false(battle.hero.is_used(S.red1_damage6.id))
	assert_eq(battle.hero.bag.remaining_count(), 1)
	assert_eq(battle.hero.bag.refill_composition, S.STANDARD_BAG)
	assert_eq(S.colors_of(battle.enemy.pool), [ManaColor.RED])
	assert_eq(random.calls, 0)


func test_later_draws_use_ids_not_overlapping_existing_mana_and_draw_from_the_remaining_bag() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED]})
	builder.enemy = Builder.CombatantState.new({"pool": [ManaColor.BLUE], "bag_contents": [ManaColor.YELLOW]})
	var battle: Battle = builder.build()
	var existing: Array = S.ids_of(battle.hero.available_mana) + S.ids_of(battle.enemy.pool)

	battle.end_turn([])

	var available: Array[Mana] = battle.enemy.available_mana
	assert_eq(available.size(), 1 + S.DRAW_COUNT)
	assert_true(available[0].is_carried)
	# 残り1個の黄を先に引き切り、不足分を補充用構成（先頭は赤）から引く。
	assert_eq(S.colors_of(available), [ManaColor.BLUE, ManaColor.YELLOW, ManaColor.RED, ManaColor.RED])
	var ids: Array = S.ids_of(available)
	var distinct: Dictionary = {}
	for id in ids:
		distinct[id] = true
	assert_eq(distinct.size(), available.size())
	for id in ids.slice(1):
		assert_false(existing.has(id))


func test_it_can_also_start_from_the_enemys_turn() -> void:
	var builder := Builder.new()
	builder.active_side = Side.ENEMY
	builder.hero = Builder.CombatantState.new({"pool": [ManaColor.RED]})
	builder.enemy = Builder.CombatantState.new({"available": [ManaColor.RED]})
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.hero.hp, S.HP - 6)


func test_a_state_impossible_midway_through_a_turn_cannot_be_built(
		params = use_parameters([
			["手番でない陣営の使えるマナ", {"enemy": {"available": [ManaColor.RED]}}],
			["手番の陣営のプール", {"hero": {"pool": [ManaColor.RED]}}],
			["当ターン抽選分が抽選数を超える", {"hero": {"available": [ManaColor.RED, ManaColor.RED, ManaColor.RED, ManaColor.RED]}}],
			["持ち越し分がプールの上限を超える", {"hero": {"carried": [ManaColor.RED, ManaColor.RED, ManaColor.RED]}}],
			["プールが上限を超える", {"enemy": {"pool": [ManaColor.RED, ManaColor.RED, ManaColor.RED]}}],
			["手札にない使用済み", {"hero": {"used": [999]}}],
			["HP0", {"enemy": {"hp": 0}}],
			["負のバリア", {"hero": {"barrier": -1}}],
		])) -> void:
	var builder := Builder.new()
	if params[1].has("hero"):
		builder.hero = Builder.CombatantState.new(params[1]["hero"])
	if params[1].has("enemy"):
		builder.enemy = Builder.CombatantState.new(params[1]["enemy"])

	assert_null(builder.build(), params[0])
	assert_push_error_count(1)


func test_carried_mana_cannot_be_put_in_the_pool() -> void:
	# ビルダーはプールに当ターン抽選分しか作らないので、内部の組み立てを直接呼ぶ。
	var carried: Array[Mana] = [Mana.new(1, ManaColor.RED, true)]
	var empty_mana: Array[Mana] = []
	var empty_ids: Array = []
	var empty_pending: Array[PendingEffect] = []

	assert_null(Combatant.restore(S.setup(), S.HP, 0, empty_mana, carried, empty_ids, S.STANDARD_BAG, empty_pending))
	assert_push_error_count(1)


func test_a_state_with_duplicate_mana_ids_cannot_be_built() -> void:
	var red: Array[Mana] = [Mana.new(1, ManaColor.RED, false)]
	var none: Array[Mana] = []
	var empty_ids: Array = []
	var empty_pending: Array[PendingEffect] = []
	var hero: Combatant = Combatant.restore(S.setup(), S.HP, 0, red, none, empty_ids, S.STANDARD_BAG, empty_pending)
	var enemy: Combatant = Combatant.restore(S.setup(), S.HP, 0, none, red, empty_ids, S.STANDARD_BAG, empty_pending)

	assert_null(Battle.from_state(hero, enemy, Side.HERO, S.ScriptedRandom.new()))
	assert_push_error_count(1)
