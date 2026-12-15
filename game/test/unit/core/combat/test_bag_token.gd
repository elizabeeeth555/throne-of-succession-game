extends GutTest
## 袋の個体のトークン（BagToken）：通常のマナは色の値そのもの。白・爆弾は置き換え前の色と強化を覚え、置き換えても個体の同一性（対応する個体）を失わない。


func test_a_plain_color_is_its_own_token_and_has_no_enhancement() -> void:
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		assert_eq(BagToken.normal(color), color)
		assert_true(BagToken.is_normal(color))
		assert_eq(BagToken.face(color), color)
		assert_eq(BagToken.enhancement(color), ManaEnhancement.NONE)
		assert_eq(BagToken.base(color), color)


func test_the_enhancement_is_kept_next_to_the_color() -> void:
	var token: int = BagToken.normal(ManaColor.BLUE, ManaEnhancement.DEFENSE)

	assert_eq(BagToken.face(token), ManaColor.BLUE)
	assert_eq(BagToken.enhancement(token), ManaEnhancement.DEFENSE)
	assert_ne(token, ManaColor.BLUE)


func test_whitening_keeps_the_enhancement_and_remembers_the_original_color() -> void:
	var token: int = BagToken.normal(ManaColor.YELLOW, ManaEnhancement.ATTACK)

	var white: int = BagToken.whitened(token)

	assert_true(BagToken.is_white(white))
	assert_false(BagToken.is_normal(white))
	assert_eq(BagToken.enhancement(white), ManaEnhancement.ATTACK)
	assert_eq(BagToken.origin_color(white), ManaColor.YELLOW)
	assert_eq(BagToken.base(white), token)


func test_bombing_keeps_the_original_and_marks_the_strong_bomb() -> void:
	var token: int = BagToken.normal(ManaColor.RED, ManaEnhancement.DEFENSE)

	var bomb: int = BagToken.bombed(token, false)
	var strong: int = BagToken.bombed(token, true)

	assert_true(BagToken.is_bomb(bomb))
	assert_false(BagToken.is_strong_bomb(bomb))
	assert_true(BagToken.is_strong_bomb(strong))
	assert_eq(BagToken.base(bomb), token)
	assert_eq(BagToken.base(strong), token)


func test_a_white_can_become_a_bomb_and_still_points_at_its_original() -> void:
	var token: int = BagToken.normal(ManaColor.BLUE)

	var bomb: int = BagToken.bombed(BagToken.whitened(token), false)

	assert_true(BagToken.is_bomb(bomb))
	assert_eq(BagToken.base(bomb), token)


func test_recoloring_makes_a_normal_mana_again_and_keeps_the_enhancement() -> void:
	var bomb: int = BagToken.bombed(BagToken.normal(ManaColor.RED, ManaEnhancement.ATTACK), true)

	var recolored: int = BagToken.recolored(bomb, ManaColor.BLUE)

	assert_true(BagToken.is_normal(recolored))
	assert_eq(recolored, BagToken.normal(ManaColor.BLUE, ManaEnhancement.ATTACK))


func test_the_enhancement_names_round_trip() -> void:
	for value in [ManaEnhancement.NONE, ManaEnhancement.ATTACK, ManaEnhancement.DEFENSE]:
		assert_eq(ManaEnhancement.from_name(ManaEnhancement.to_name(value)), value)
	assert_eq(ManaEnhancement.from_name("Unknown"), -1)
