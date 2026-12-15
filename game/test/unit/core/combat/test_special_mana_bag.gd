extends GutTest
## 袋の個体の置き換え（爆弾・白・再編）：同じ個体の位置を保ち、再シャッフルしない。補充用構成・予約袋の対応する個体も更新する。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")

const R: int = ManaColor.RED
const B: int = ManaColor.BLUE
const Y: int = ManaColor.YELLOW


func _bag(contents: Array[int], composition: Array[int] = []) -> ManaBag:
	return ManaBag.create(composition if not composition.is_empty() else contents, contents)


func test_counting_is_by_face_regardless_of_the_enhancement() -> void:
	var bag := _bag([R, BagToken.normal(R, ManaEnhancement.ATTACK), B, BagToken.whitened(Y), BagToken.bombed(R, false)])

	assert_eq(bag.count_of(ManaColor.RED), 2)
	assert_eq(bag.count_of(ManaColor.BLUE), 1)
	assert_eq(bag.count_of(ManaColor.YELLOW), 0)
	assert_eq(bag.count_of(ManaColor.WHITE), 1)
	assert_eq(bag.count_of(BagToken.BOMB), 1)
	assert_eq(bag.bomb_count(), 1)
	assert_eq(bag.enhanced_count(), 1)


func test_replacing_keeps_the_position_and_the_other_individuals() -> void:
	var bag := _bag([R, B, Y, R])

	assert_true(bag.replace_at(2, BagToken.bombed(Y, false)))

	assert_eq(bag.tokens()[0], R)
	assert_eq(bag.tokens()[1], B)
	assert_true(BagToken.is_bomb(bag.tokens()[2]))
	assert_eq(bag.tokens()[3], R)
	assert_eq(bag.remaining_count(), 4)


func test_replacing_outside_the_bag_does_nothing() -> void:
	var bag := _bag([R])

	assert_false(bag.replace_at(1, B))
	assert_push_error_count(1)
	assert_eq(bag.tokens(), [R] as Array[int])


func test_bomb_placement_is_refused_at_the_cap_or_when_nothing_can_be_replaced() -> void:
	var bomb: int = BagToken.bombed(R, false)

	assert_eq(_bag([R, B]).bomb_placement_error(), "")
	assert_ne(_bag([bomb, bomb, R]).bomb_placement_error(), "")
	assert_ne(_bag([bomb]).bomb_placement_error(), "")
	assert_ne(ManaBag.create([R] as Array[int], [] as Array[int]).bomb_placement_error(), "")


func test_the_bomb_count_includes_the_reserve_bag() -> void:
	var bomb: int = BagToken.bombed(R, false)
	var bag := ManaBag.create_ordered([R, B, Y] as Array[int], 3, [R] as Array[int], [bomb, B, Y] as Array[int])

	assert_eq(bag.bomb_count(), 1)
	assert_eq(bag.reserve_tokens(), [bomb, B, Y] as Array[int])


func test_a_composition_replacement_prefers_the_same_token_then_the_same_base() -> void:
	var white_red: int = BagToken.whitened(R)
	var bag := _bag([R], [white_red, R, B])

	assert_true(bag.replace_in_composition(R, Y))
	assert_eq(bag.refill_composition, [white_red, Y, B] as Array[int])

	# 同じトークンがなければ、置き換え前のマナが同じ個体に対応する（爆弾・白は元の色の個体）。
	var other := _bag([R], [R, B, B])
	assert_true(other.replace_in_composition(BagToken.bombed(B, false), Y))
	assert_eq(other.refill_composition, [R, Y, B] as Array[int])


func test_a_composition_replacement_without_a_corresponding_individual_does_nothing() -> void:
	var bag := _bag([R], [R, R])

	assert_false(bag.replace_in_composition(B, Y))
	assert_eq(bag.refill_composition, [R, R] as Array[int])


func test_the_reserve_is_updated_only_at_the_corresponding_individual() -> void:
	var bag := ManaBag.create_ordered([R, B, Y] as Array[int], 3, [R] as Array[int], [B, R, Y] as Array[int])

	assert_true(bag.replace_in_reserve(R, BagToken.whitened(R)))

	assert_eq(bag.reserve_tokens(), [B, BagToken.whitened(R), Y] as Array[int])
	assert_false(bag.replace_in_reserve(BagToken.normal(Y, ManaEnhancement.ATTACK), B))


func test_refilling_an_empty_bag_uses_the_composition_or_the_reserve_without_shuffling_a_plain_bag() -> void:
	var plain := ManaBag.create([R, B, Y] as Array[int], [] as Array[int])
	var random := S.ScriptedRandom.new()

	assert_eq(plain.contents_after_refill(), [R, B, Y] as Array[int])
	assert_true(plain.refill_if_empty(random))
	assert_eq(plain.tokens(), [R, B, Y] as Array[int])
	assert_eq(random.calls, 0)
	assert_false(plain.refill_if_empty(random))

	var ordered := ManaBag.create_ordered([R, B, Y] as Array[int], 2, [] as Array[int], [Y, B, R] as Array[int])
	assert_eq(ordered.contents_after_refill(), [Y, B, R] as Array[int])
	assert_true(ordered.refill_if_empty(random))
	assert_eq(ordered.tokens(), [Y, B, R] as Array[int])


func test_drawing_a_face_takes_one_of_that_face_and_leaves_the_rest() -> void:
	var white: int = BagToken.whitened(B)
	var bag := _bag([R, white, Y, white])
	var random := S.ScriptedRandom.new([1])

	var drawn: int = bag.draw_face(ManaColor.WHITE, random)

	assert_eq(drawn, white)
	assert_eq(bag.tokens(), [R, white, Y] as Array[int])
	assert_eq(random.last_max_value, 2)


func test_the_copy_keeps_the_replaced_individuals_independently() -> void:
	var bag := _bag([R, B])
	var copy := bag.copy()

	copy.replace_at(0, BagToken.bombed(R, false))
	copy.replace_in_composition(R, Y)

	assert_eq(bag.tokens(), [R, B] as Array[int])
	assert_eq(bag.refill_composition, [R, B] as Array[int])
	assert_true(BagToken.is_bomb(copy.tokens()[0]))
	assert_eq(copy.refill_composition, [Y, B] as Array[int])
