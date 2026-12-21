extends GutTest
## 報酬・カード獲得のカード候補の抽選（M4-REWARD-001）：レア枠の確率・自流派の保証・除外・重複禁止・候補不足。

const R = preload("res://test/unit/core/run/run_test_support.gd")

const SAMPLES: int = 400


## 引く値を台本で決める乱数。next_below は台本の値を max_value 未満に切って返す。
class ScriptedRandom extends RandomSource:
	var values: Array[int] = []
	var asked: Array[int] = []

	func _init(p_values: Array[int] = []) -> void:
		values = p_values.duplicate()

	func next_below(max_value: int) -> int:
		asked.append(max_value)
		var value: int = 0 if values.is_empty() else values.pop_front()
		return mini(value, max_value - 1)


func _owned(ids: Array[String] = []) -> Array[String]:
	return ids


func _style_of(id: String) -> int:
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		if R.reward_pool().commons_of(style).has(id):
			return style
	return -1


func _is_rare(id: String) -> bool:
	return R.reward_pool().rares().has(id)


func test_the_rare_chance_per_slot_depends_on_the_source() -> void:
	assert_eq(RewardRules.rare_percents(RewardSource.NORMAL_BATTLE), [1, 1, 1])
	assert_eq(RewardRules.rare_percents(RewardSource.ELITE_BATTLE), [60, 1, 1])
	assert_eq(RewardRules.rare_percents(RewardSource.CARD_EVENT), [5, 5, 5])
	assert_eq(RewardRules.rare_percents(RewardSource.MERCHANT), [2, 2, 2])


func test_rolling_below_the_percent_makes_a_rare_slot_and_the_boundary_is_exclusive() -> void:
	# 通常戦：1番目の判定が0（1%未満）ならレア、1ならレアでない。
	var rare := RewardRules.draw_candidates(RewardSource.NORMAL_BATTLE, R.reward_pool(), _owned(), CardStyle.POWER,
		ScriptedRandom.new([0, 1, 1, 0] as Array[int]))
	assert_true(_is_rare(rare[0]))
	assert_false(_is_rare(rare[1]))
	assert_false(_is_rare(rare[2]))

	var none := RewardRules.draw_candidates(RewardSource.NORMAL_BATTLE, R.reward_pool(), _owned(), CardStyle.POWER,
		ScriptedRandom.new([1, 1, 1] as Array[int]))
	assert_eq(none.filter(_is_rare).size(), 0)


func test_elite_first_slot_is_rare_when_the_roll_is_below_60() -> void:
	var rolled_59 := RewardRules.draw_candidates(RewardSource.ELITE_BATTLE, R.reward_pool(), _owned(), CardStyle.GUARD,
		ScriptedRandom.new([59, 50, 50] as Array[int]))
	assert_true(_is_rare(rolled_59[0]))
	var rolled_60 := RewardRules.draw_candidates(RewardSource.ELITE_BATTLE, R.reward_pool(), _owned(), CardStyle.GUARD,
		ScriptedRandom.new([60, 50, 50] as Array[int]))
	assert_false(_is_rare(rolled_60[0]))


func test_battle_rewards_always_have_three_distinct_cards_and_one_own_style_common() -> void:
	var random := DeterministicRandom.from_seed(42)
	for source in [RewardSource.NORMAL_BATTLE, RewardSource.ELITE_BATTLE]:
		for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
			for i in SAMPLES:
				var offer := RewardRules.draw_candidates(source, R.reward_pool(), _owned(), style, random)
				assert_eq(offer.size(), RewardRules.SLOTS)
				var unique: Dictionary = {}
				for id in offer:
					unique[id] = true
				assert_eq(unique.size(), offer.size(), "提示内の同名重複：%s" % [offer])
				var own_commons: int = offer.filter(func(id: String) -> bool: return _style_of(id) == style).size()
				# 3枠すべてがレアになる確率はテストの標本では起きない（通常戦1%³・エリート0.6×1%²）が、起きた場合は保証の対象外なので数えない。
				if offer.any(func(id: String) -> bool: return not _is_rare(id)):
					assert_gte(own_commons, 1, "自流派の通常候補が1枠もない：%s" % [offer])


func test_the_own_style_guarantee_takes_the_first_common_slot_even_if_a_rare_comes_first() -> void:
	# エリートの1枠目がレア（0）、2・3枠目は通常。保証は2枠目（最初の通常枠）。
	var random := ScriptedRandom.new([0, 50, 50, 0, 0, 0, 0] as Array[int])
	var offer := RewardRules.draw_candidates(RewardSource.ELITE_BATTLE, R.reward_pool(), _owned(), CardStyle.TECHNIQUE, random)
	assert_true(_is_rare(offer[0]))
	assert_eq(_style_of(offer[1]), CardStyle.TECHNIQUE)


func test_without_a_legal_own_style_common_the_slot_is_filled_from_the_other_legal_commons() -> void:
	var owned := _owned()
	for id in R.reward_pool().commons_of(CardStyle.GUARD):
		owned.append(id)
		owned.append(id)

	var random := DeterministicRandom.from_seed(7)
	for i in SAMPLES:
		var offer := RewardRules.draw_candidates(RewardSource.NORMAL_BATTLE, R.reward_pool(), owned, CardStyle.GUARD, random)
		assert_eq(offer.size(), RewardRules.SLOTS)
		for id in offer:
			assert_ne(_style_of(id), CardStyle.GUARD)


func test_cards_owned_twice_are_excluded_and_a_card_owned_once_can_still_appear() -> void:
	var owned := _owned(["c_power_0", "c_power_0", "c_power_1"] as Array[String])
	var seen_once: bool = false
	var random := DeterministicRandom.from_seed(3)
	for i in SAMPLES * 3:
		var offer := RewardRules.draw_candidates(RewardSource.NORMAL_BATTLE, R.reward_pool(), owned, CardStyle.POWER, random)
		assert_false(offer.has("c_power_0"))
		seen_once = seen_once or offer.has("c_power_1")
	assert_true(seen_once)


func test_the_card_event_offers_only_the_chosen_style_commons_and_may_include_rares() -> void:
	var random := DeterministicRandom.from_seed(11)
	var rare_count: int = 0
	for i in SAMPLES * 3:
		var offer := RewardRules.draw_candidates(RewardSource.CARD_EVENT, R.reward_pool(), _owned(), CardStyle.GUARD, random)
		assert_eq(offer.size(), RewardRules.SLOTS)
		for id in offer:
			if _is_rare(id):
				rare_count += 1
			else:
				assert_eq(_style_of(id), CardStyle.GUARD)
	# 各枠5%なので、1200回×3枠で180個ほどのレアが出る。
	assert_gt(rare_count, 100)
	assert_lt(rare_count, 260)


func test_the_card_event_has_no_own_style_guarantee_beyond_its_scope() -> void:
	var offer := RewardRules.draw_candidates(RewardSource.CARD_EVENT, R.reward_pool(), _owned(), CardStyle.POWER,
		ScriptedRandom.new([50, 50, 50] as Array[int]))
	assert_eq(offer.filter(func(id: String) -> bool: return _style_of(id) == CardStyle.POWER).size(), 3)


func test_the_card_event_fills_from_other_legal_cards_when_the_style_runs_short_and_shrinks_when_nothing_is_left() -> void:
	var pool := RewardPool.create({CardStyle.POWER: ["a_1", "a_2"], CardStyle.GUARD: ["b_1"], CardStyle.TECHNIQUE: []}, ["r_1"] as Array[String])
	var random := DeterministicRandom.from_seed(5)

	var short := RewardRules.draw_candidates(RewardSource.CARD_EVENT, pool, _owned(), CardStyle.POWER, ScriptedRandom.new([50, 50, 50] as Array[int]))
	assert_eq(short.size(), 3)
	assert_true(short.has("a_1") and short.has("a_2"))

	var owned := _owned(["a_1", "a_1", "a_2", "a_2", "b_1", "b_1"] as Array[String])
	var last := RewardRules.draw_candidates(RewardSource.CARD_EVENT, pool, owned, CardStyle.POWER, random)
	assert_eq(last, ["r_1"] as Array[String])

	owned.append_array(["r_1", "r_1"] as Array[String])
	assert_eq(RewardRules.draw_candidates(RewardSource.CARD_EVENT, pool, owned, CardStyle.POWER, random).size(), 0)


func test_a_rare_slot_with_no_legal_rare_becomes_a_common() -> void:
	var owned := _owned()
	for id in R.reward_pool().rares():
		owned.append(id)
		owned.append(id)
	var offer := RewardRules.draw_candidates(RewardSource.ELITE_BATTLE, R.reward_pool(), owned, CardStyle.POWER,
		ScriptedRandom.new([0, 50, 50] as Array[int]))
	assert_eq(offer.size(), 3)
	assert_eq(offer.filter(_is_rare).size(), 0)


func test_the_merchant_has_no_own_style_guarantee() -> void:
	# 台本は常に先頭の候補を選ぶ。保証があれば自流派（技）の通常候補が入るが、行商人は全流派の先頭から選ぶ。
	var offer := RewardRules.draw_candidates(RewardSource.MERCHANT, R.reward_pool(), _owned(), CardStyle.TECHNIQUE,
		ScriptedRandom.new([50, 50, 50] as Array[int]))
	assert_eq(offer.size(), 3)
	assert_eq(_style_of(offer[0]), CardStyle.POWER)


func test_the_same_random_gives_the_same_offer() -> void:
	var a := RewardRules.draw_candidates(RewardSource.NORMAL_BATTLE, R.reward_pool(), _owned(), CardStyle.POWER, DeterministicRandom.from_seed(99))
	var b := RewardRules.draw_candidates(RewardSource.NORMAL_BATTLE, R.reward_pool(), _owned(), CardStyle.POWER, DeterministicRandom.from_seed(99))
	assert_eq(a, b)


func test_gold_and_source_by_battle_kind() -> void:
	assert_eq(RewardRules.gold_for(MapNodeKind.NORMAL_BATTLE), 30)
	assert_eq(RewardRules.gold_for(MapNodeKind.ELITE_BATTLE), 50)
	assert_eq(RewardRules.gold_for(MapNodeKind.KING_BATTLE), 0)
	assert_eq(RewardRules.source_for(MapNodeKind.NORMAL_BATTLE), RewardSource.NORMAL_BATTLE)
	assert_eq(RewardRules.source_for(MapNodeKind.ELITE_BATTLE), RewardSource.ELITE_BATTLE)
	assert_eq(RewardRules.source_for(MapNodeKind.MERCHANT), -1)


func test_a_pool_with_duplicate_or_invalid_ids_is_refused() -> void:
	assert_null(RewardPool.create({CardStyle.POWER: ["a_1", "a_1"]}, [] as Array[String]))
	assert_null(RewardPool.create({CardStyle.POWER: ["a_1"]}, ["a_1"] as Array[String]))
	assert_null(RewardPool.create({CardStyle.POWER: ["Not An Id"]}, [] as Array[String]))
	assert_null(RewardPool.create({99: ["a_1"]}, [] as Array[String]))
	assert_push_error_count(4)
