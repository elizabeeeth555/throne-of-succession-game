extends GutTest
## 報酬・カード獲得の候補の母集団：初期専用の3種を含まず、流派ごとの通常カードと全流派のレアカードからなる。

const INITIAL_ONLY: Array[String] = ["basic_attack", "basic_defense", "basic_support"]


func test_the_pool_has_no_initial_only_cards() -> void:
	var pool := RewardCatalog.pool()
	var all: Array[String] = pool.all_commons() + pool.rares()
	for id in INITIAL_ONLY:
		assert_false(all.has(id), id)


func test_every_pool_card_exists_in_the_catalog_and_appears_once() -> void:
	var pool := RewardCatalog.pool()
	var all: Array[String] = pool.all_commons() + pool.rares()
	var unique: Dictionary = {}
	for id in all:
		assert_true(CardCatalog.contains(id), id)
		unique[id] = true
	assert_eq(unique.size(), all.size())


func test_commons_are_grouped_by_the_cards_own_style_and_include_the_starting_style_cards() -> void:
	var pool := RewardCatalog.pool()
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		var ids := pool.commons_of(style)
		assert_false(ids.is_empty())
		for id in ids:
			assert_eq(CardCatalog.get_definition(id).style, style, id)
	assert_true(pool.commons_of(CardStyle.POWER).has("power_strike"))
	assert_true(pool.commons_of(CardStyle.GUARD).has("parry"))
	assert_true(pool.commons_of(CardStyle.TECHNIQUE).has("branch_art"))
	assert_true(pool.commons_of(CardStyle.COMMON).is_empty())


func test_the_rares_are_the_six_rare_cards_in_the_catalog() -> void:
	assert_eq(RewardCatalog.pool().rares(), ["tenjin", "warfire", "mirror_realm", "guardian_oath", "tune", "three_colors"] as Array[String])


func test_every_pool_card_can_be_turned_into_a_battle_card() -> void:
	for id in RewardCatalog.pool().all_commons() + RewardCatalog.pool().rares():
		var card := CardInstance.new(1, CardCatalog.get_definition(id), false)
		assert_ne(PlayableText.describe(card), "", id)
