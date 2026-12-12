extends GutTest
## マナと袋（英雄側の袋と、陣営ごとの補充）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")


func test_non_replacement_draw_and_refill_on_next_draw() -> void:
	var battle: Battle = S.create([], [], S.HP, S.HP, DeterministicRandom.from_seed(42))
	for turn in 3:
		assert_eq(battle.hero.bag.remaining_count(), 6 - turn * 3)
		if turn < 2:
			S.pass_round(battle)
	# 3自ターンで9個を引き切っても、空のまま残す（先回りして補充しない）。
	assert_eq(battle.hero.bag.remaining_count(), 0)
	S.pass_round(battle)
	assert_eq(battle.hero.bag.remaining_count(), 6)


func test_drawing_through_the_bag_yields_the_composition_colors() -> void:
	var battle: Battle = S.create([], [], S.HP, S.HP, DeterministicRandom.from_seed(7))
	var drawn: Array = []
	for turn in 3:
		drawn.append_array(S.colors_of(battle.hero.available_mana))
		S.pass_round(battle)
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		assert_eq(drawn.count(color), 3)


# 袋の残りを使い切ってから、足りない分を補充した袋から引く。
func test_remaining_under_draw_count_is_drawn_first_then_refill(remaining: int = use_parameters([1, 2])) -> void:
	# 末尾 remaining 個だけ黄にした構成。乱数0固定なので、2自ターン後に黄だけが残る。
	var bag: Array[int] = []
	for i in 6:
		bag.append(ManaColor.RED)
	for i in remaining:
		bag.append(ManaColor.YELLOW)
	var battle: Battle = S.create(bag)
	S.pass_round(battle)
	assert_eq(battle.hero.bag.remaining_count(), remaining)
	S.pass_round(battle)
	var drawn: Array[Mana] = battle.hero.available_mana
	assert_eq(drawn.size(), S.DRAW_COUNT)
	for i in drawn.size():
		assert_eq(drawn[i].color, ManaColor.YELLOW if i < remaining else ManaColor.RED)
	assert_eq(battle.hero.bag.remaining_count(), bag.size() - (S.DRAW_COUNT - remaining))
	assert_eq(S.ids_of(drawn).size(), S.DRAW_COUNT)
	var distinct: Dictionary = {}
	for id in S.ids_of(drawn):
		distinct[id] = true
	assert_eq(distinct.size(), S.DRAW_COUNT)


func test_refill_uses_each_sides_own_composition() -> void:
	var battle: Battle = S.create([], [ManaColor.BLUE])
	battle.end_turn([])
	# 1個の構成なので、1個引くたびに空になり、同じ構成で補充される。
	for mana in battle.enemy.available_mana:
		assert_eq(mana.color, ManaColor.BLUE)
	assert_eq(battle.enemy.available_mana.size(), S.DRAW_COUNT)
	assert_eq(battle.enemy.bag.remaining_count(), 0)
	assert_eq(battle.enemy.bag.refill_composition, [ManaColor.BLUE])
	# 英雄の袋は英雄の構成のまま。
	assert_eq(battle.hero.bag.refill_composition, S.STANDARD_BAG)


func test_drawn_individual_is_chosen_by_the_given_random_from_the_remainder() -> void:
	# 残り9個から8番目（黄）、残り8個から3番目（青）、残り7個から0番目（赤）。
	var random := S.ScriptedRandom.new([8, 3, 0])
	var battle: Battle = S.create([], [], S.HP, S.HP, random)
	assert_eq(S.colors_of(battle.hero.available_mana), [ManaColor.YELLOW, ManaColor.BLUE, ManaColor.RED])
	assert_eq(random.calls, 3)
	assert_eq(random.last_max_value, 7)
	assert_eq(battle.hero.bag.count_of(ManaColor.RED), 2)
	assert_eq(battle.hero.bag.count_of(ManaColor.BLUE), 2)
	assert_eq(battle.hero.bag.count_of(ManaColor.YELLOW), 2)


func test_mana_ids_do_not_collide_across_sides() -> void:
	var battle: Battle = S.create()
	var ids: Array = S.ids_of(battle.hero.available_mana)
	battle.end_turn([])
	ids.append_array(S.ids_of(battle.enemy.available_mana))
	var distinct: Dictionary = {}
	for id in ids:
		distinct[id] = true
	assert_eq(distinct.size(), 6)


func test_empty_composition_is_rejected() -> void:
	assert_null(ManaBag.create([]))
	assert_push_error("マナ袋の構成が空です。")
