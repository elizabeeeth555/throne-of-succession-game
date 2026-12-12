extends GutTest
## マナプール。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")

# 英雄は 赤・青・黄 → 赤・赤・青 → … の順に引く。
const HERO_BAG: Array[int] = [
	ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW,
	ManaColor.RED, ManaColor.RED, ManaColor.BLUE,
	ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW,
]


func test_saves_zero_to_two_from_the_turn_draw_and_carries_them_over(count: int = use_parameters([0, 1, 2])) -> void:
	var battle: Battle = S.create(HERO_BAG)
	var saved: Array[Mana] = battle.hero.available_mana.slice(0, count)
	var saved_ids: Array[int] = []
	saved_ids.assign(S.ids_of(saved))
	assert_eq(battle.end_turn(saved_ids), "")
	# 相手ターン中はプールで待機し、使えるマナには含まれない。
	assert_eq(S.ids_of(battle.hero.pool), saved_ids)
	assert_true(battle.hero.available_mana.is_empty())
	battle.end_turn([])
	assert_true(battle.hero.pool.is_empty())
	var carried: Array = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.is_carried)
	assert_eq(S.ids_of(carried), saved_ids)
	assert_eq(S.colors_of(carried), S.colors_of(saved))
	assert_eq(battle.hero.available_mana.size(), count + S.DRAW_COUNT)


func test_saving_three_or_more_is_rejected_and_state_unchanged() -> void:
	var battle: Battle = S.create(HERO_BAG)
	var before: String = S.snapshot(battle)
	var all_ids: Array[int] = []
	all_ids.assign(S.ids_of(battle.hero.available_mana))
	assert_ne(battle.end_turn(all_ids), "")
	assert_eq(S.snapshot(battle), before)


func test_duplicate_or_unusable_mana_is_rejected_and_state_unchanged() -> void:
	var battle: Battle = S.create(HERO_BAG)
	var red: int = S.ids(battle, [ManaColor.RED])[0]
	var blue: int = S.ids(battle, [ManaColor.BLUE])[0]
	battle.play(PlayRequest.new(S.red1_damage6.id, [red]))
	var before: String = S.snapshot(battle)
	assert_ne(battle.end_turn([blue, blue]), "")
	# 支払いに使ったマナ、存在しないIDは保存できない。
	assert_ne(battle.end_turn([red]), "")
	assert_ne(battle.end_turn([999]), "")
	assert_eq(S.snapshot(battle), before)


func test_carried_mana_can_be_combined_with_drawn_mana_to_pay() -> void:
	var battle: Battle = S.create(HERO_BAG)
	var carried_red: int = S.ids(battle, [ManaColor.RED])[0]
	battle.end_turn([carried_red])
	battle.end_turn([])
	# 次の自ターンの抽選分は 赤・赤・青。持ち越しの赤と抽選の赤で重撃を払う。
	var fresh_red: int = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.color == ManaColor.RED and not m.is_carried)[0].id
	battle.play(PlayRequest.new(S.red2_damage14.id, [carried_red, fresh_red]))
	assert_eq(battle.enemy.hp, S.HP - 14)


func test_carried_mana_cannot_be_resaved_and_vanishes_if_unused() -> void:
	var battle: Battle = S.create(HERO_BAG)
	var carried: Array[int] = []
	carried.assign(S.ids_of(battle.hero.available_mana.slice(0, 2)))
	battle.end_turn(carried)
	battle.end_turn([])
	var before: String = S.snapshot(battle)
	assert_ne(battle.end_turn([carried[0]]), "")
	assert_eq(S.snapshot(battle), before)
	battle.end_turn([])
	assert_true(battle.hero.pool.is_empty())
	assert_true(battle.hero.available_mana.is_empty())
	battle.end_turn([])
	for mana in battle.hero.available_mana:
		assert_false(carried.has(mana.id) or mana.is_carried)


func test_only_drawn_mana_can_be_saved_when_mixed_with_carried() -> void:
	var battle: Battle = S.create(HERO_BAG)
	var carried: int = S.ids(battle, [ManaColor.YELLOW])[0]
	battle.end_turn([carried])
	battle.end_turn([])
	var fresh: Array[int] = []
	for mana in battle.hero.available_mana:
		if not mana.is_carried and fresh.size() < 2:
			fresh.append(mana.id)
	battle.end_turn(fresh)
	assert_eq(S.ids_of(battle.hero.pool), fresh)
	for mana in battle.hero.pool:
		assert_false(mana.is_carried)


func test_unsaved_mana_vanishes_and_does_not_return_to_the_bag() -> void:
	var battle: Battle = S.create(HERO_BAG)
	var bag_before: int = battle.hero.bag.remaining_count()
	battle.end_turn([battle.hero.available_mana[0].id])
	assert_true(battle.hero.available_mana.is_empty())
	assert_eq(battle.hero.pool.size(), 1)
	assert_eq(battle.hero.bag.remaining_count(), bag_before)
