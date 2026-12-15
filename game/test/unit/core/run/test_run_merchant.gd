extends GutTest
## 行商人（M4-SHOP-001）：3商品・購入45・強化35／50（1個体1回）・リロール（無料1回→10/15/25/40…、未購入枠のみ、成功だけ回数を進める）・補充10・上限9枚の交換・保存。

const R = preload("res://test/unit/core/run/run_test_support.gd")


func _pool() -> RewardPool:
	return RewardPool.create(R.reward_pool()._commons, ["power_strike", "r_b", "r_c"] as Array[String])


func _at_merchant(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	while true:
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == MapNodeKind.MERCHANT:
				node = candidate
		R.move_next(run, node.id.lane)
		if node.kind == MapNodeKind.MERCHANT:
			return run
		R.clear(run)
	return run


func _begun(seed_value: int = 1, gold: int = 1000) -> RunState:
	var run := _at_merchant(seed_value)
	assert_eq(run.begin_merchant(_pool()), "")
	run.gold = gold
	return run


func _stock(run: RunState) -> Array:
	return run.shop_offer.slots.duplicate()


func test_the_merchant_is_recognised_only_on_its_node() -> void:
	assert_true(_at_merchant().is_merchant())
	assert_false(R.start().is_merchant())
	assert_ne(R.start().begin_merchant(_pool()), "")
	assert_null(R.start().shop_offer)


func test_three_distinct_goods_are_offered_and_fixed_once_drawn() -> void:
	for seed_value in range(1, 30):
		var run := _begun(seed_value)
		var stock: Array = _stock(run)
		assert_eq(stock.size(), 3)
		assert_false(stock.has(""))
		assert_eq(stock.size(), Dictionary(stock.reduce(func(d: Dictionary, id: String) -> Dictionary: d[id] = true; return d, {})).size())
		assert_eq(run.begin_merchant(_pool()), "")
		assert_eq(_stock(run), stock, "確定済みなら引き直さない")


func test_the_prices_are_fixed() -> void:
	assert_eq(ShopRules.BUY_PRICE, 45)
	assert_eq(ShopRules.UPGRADE_PRICE, 35)
	assert_eq(ShopRules.RARE_UPGRADE_PRICE, 50)
	assert_eq(ShopRules.REFILL_PRICE, 10)


func test_the_paid_reroll_price_follows_the_formula() -> void:
	var prices: Array = []
	for n in range(1, 7):
		prices.append(ShopRules.paid_reroll_price(n))
	assert_eq(prices, [10, 15, 25, 40, 60, 85])
	assert_eq(ShopRules.next_reroll_price(false, 0), 0)
	assert_eq(ShopRules.next_reroll_price(true, 0), 10)
	assert_eq(ShopRules.next_reroll_price(true, 3), 40)


func test_buying_adds_to_the_reserve_unupgraded_and_leaves_the_slot_empty() -> void:
	var run := _begun()
	var bought: String = run.shop_offer.slots[1]
	assert_eq(run.merchant_buy(1), "")

	assert_eq(run.gold, 955)
	assert_eq(run.reserve.size(), 1)
	assert_eq(run.reserve[0].card, bought)
	assert_false(run.reserve[0].is_upgraded)
	assert_eq(run.shop_offer.slots[1], "")
	assert_true(run.shop_offer.purchased[1])
	assert_eq(run.phase, RunPhase.EVENT)
	assert_true(run.is_merchant(), "購入後も店内に残る")
	assert_ne(run.merchant_buy(1), "", "購入済みの枠は買えない")


func test_buying_needs_enough_gold_and_a_valid_slot_and_changes_nothing_on_failure() -> void:
	var run := _begun(1, 44)
	var stock: Array = _stock(run)
	assert_ne(run.merchant_buy(0), "")
	assert_eq(run.gold, 44)
	assert_eq(_stock(run), stock)
	assert_eq(run.reserve.size(), 0)
	run.gold = 100
	assert_ne(run.merchant_buy(3), "")
	assert_ne(run.merchant_buy(-1), "")
	assert_ne(run.merchant_buy(0, 3), "", "上限未満では交換を指定できない")
	assert_eq(run.gold, 100)
	assert_eq(run.card_count(), 5)


func test_buying_outside_the_merchant_changes_nothing() -> void:
	var run: RunState = R.start()
	run.gold = 100
	assert_ne(run.merchant_buy(0), "")
	assert_ne(run.merchant_upgrade(1, _pool()), "")
	assert_ne(run.merchant_reroll(_pool()), "")
	assert_ne(run.merchant_refill(_pool()), "")
	assert_eq(run.gold, 100)


func _fill_to_nine(run: RunState) -> void:
	while run.card_count() < RewardRules.MAX_CARDS:
		var open: Array[int] = run.shop_offer.open_slots()
		if open.is_empty():
			assert_eq(run.merchant_refill(_pool()), "")
			continue
		assert_eq(run.merchant_buy(open[0]), "")


func test_at_nine_cards_buying_needs_an_exchange_and_replaces_in_place() -> void:
	var run := _begun(3, 2000)
	_fill_to_nine(run)
	assert_true(run.needs_exchange())
	var open: Array[int] = run.shop_offer.open_slots()
	if open.is_empty():
		run.merchant_refill(_pool())
		open = run.shop_offer.open_slots()
	var slot: int = open[0]
	var gold: int = run.gold
	var incoming: String = run.shop_offer.slots[slot]

	assert_ne(run.merchant_buy(slot), "", "交換するカードの指定が要る")
	assert_ne(run.merchant_buy(slot, 9999), "")
	assert_eq(run.gold, gold)
	assert_eq(run.shop_offer.slots[slot], incoming, "失敗では在庫が変わらない")

	var target: RunCard = run.deck[2]
	assert_eq(run.merchant_buy(slot, target.id), "")
	assert_eq(run.gold, gold - 45)
	assert_eq(run.card_count(), 9)
	assert_eq(run.deck[2].card, incoming, "同じ位置に入る")
	assert_eq(run.deck[2].id, run.next_card_id - 1)
	assert_eq(run.shop_offer.slots[slot], "")


func test_upgrading_costs_35_for_a_common_and_50_for_a_rare() -> void:
	var run := _begun()
	var common: RunCard = run.deck[0]
	var rare: RunCard = run.deck[4]
	assert_eq(rare.card, "power_strike")
	assert_eq(run.upgrade_price(common.id, _pool()), 35)
	assert_eq(run.upgrade_price(rare.id, _pool()), 50)
	assert_eq(run.upgrade_price(9999, _pool()), -1)

	assert_eq(run.merchant_upgrade(common.id, _pool()), "")
	assert_eq(run.gold, 965)
	assert_true(run.deck[0].is_upgraded)
	assert_eq(run.deck[0].id, common.id)
	assert_eq(run.merchant_upgrade(rare.id, _pool()), "")
	assert_eq(run.gold, 915)
	assert_true(run.deck[4].is_upgraded)
	assert_true(run.is_merchant(), "強化後も店内に残る")


func test_each_card_can_be_upgraded_only_once_and_reserve_cards_too() -> void:
	var run := _begun()
	var id: int = run.deck[1].id
	assert_eq(run.merchant_upgrade(id, _pool()), "")
	var gold: int = run.gold
	assert_ne(run.merchant_upgrade(id, _pool()), "")
	assert_eq(run.gold, gold)

	run.merchant_buy(0)
	var reserve_id: int = run.reserve[0].id
	assert_eq(run.merchant_upgrade(reserve_id, _pool()), "")
	assert_true(run.reserve[0].is_upgraded)


func test_upgrading_needs_gold_and_a_held_card() -> void:
	var run := _begun(1, 34)
	assert_ne(run.merchant_upgrade(run.deck[0].id, _pool()), "")
	assert_false(run.deck[0].is_upgraded)
	assert_eq(run.gold, 34)
	run.gold = 100
	assert_ne(run.merchant_upgrade(9999, _pool()), "")
	run.gold = 49
	assert_ne(run.merchant_upgrade(run.deck[4].id, _pool()), "", "レアは50")


func test_the_first_reroll_is_free_then_10_15_25_40() -> void:
	var run := _begun(1, 1000)
	var paid: Array = []
	for i in 5:
		var before: int = run.gold
		assert_eq(run.merchant_reroll(_pool()), "")
		paid.append(before - run.gold)
	assert_eq(paid, [0, 10, 15, 25, 40])
	assert_true(run.shop_free_reroll_used)
	assert_eq(run.shop_paid_rerolls, 4)
	assert_eq(run.next_reroll_price(), 60)


func test_a_failed_reroll_does_not_use_up_a_count() -> void:
	var run := _begun(1, 0)
	assert_eq(run.merchant_reroll(_pool()), "", "無料")
	assert_eq(run.shop_paid_rerolls, 0)
	var stock: Array = _stock(run)
	assert_ne(run.merchant_reroll(_pool()), "", "通貨0では有料不可")
	assert_eq(run.shop_paid_rerolls, 0)
	assert_eq(_stock(run), stock)
	run.gold = 10
	assert_eq(run.merchant_reroll(_pool()), "")
	assert_eq(run.shop_paid_rerolls, 1)
	assert_eq(run.gold, 0)


func test_rerolling_redraws_only_unpurchased_slots() -> void:
	for seed_value in range(1, 25):
		var run := _begun(seed_value)
		run.merchant_buy(1)
		assert_eq(run.merchant_reroll(_pool()), "")
		assert_eq(run.shop_offer.slots[1], "", "購入済みの枠は空のまま")
		assert_true(run.shop_offer.purchased[1])
		assert_ne(run.shop_offer.slots[0], "")
		assert_ne(run.shop_offer.slots[2], "")
		assert_ne(run.shop_offer.slots[0], run.shop_offer.slots[2])
		var owned: Array[String] = []
		for card in run.deck + run.reserve:
			owned.append(card.card)
		for slot in [0, 2]:
			assert_lt(owned.count(run.shop_offer.slots[slot]), RewardRules.MAX_SAME_NAME)


func test_refill_only_after_all_three_are_bought_and_does_not_change_reroll_counts() -> void:
	var run := _begun()
	assert_ne(run.merchant_refill(_pool()), "", "未購入の枠がある間は補充できない")
	run.merchant_reroll(_pool())
	run.merchant_reroll(_pool())
	var free_used: bool = run.shop_free_reroll_used
	var paid: int = run.shop_paid_rerolls
	for slot in 3:
		assert_eq(run.merchant_buy(slot), "")
	assert_true(run.shop_offer.is_sold_out())
	assert_ne(run.merchant_reroll(_pool()), "", "全枠購入済みはリロールではなく補充")
	var gold: int = run.gold

	assert_eq(run.merchant_refill(_pool()), "")
	assert_eq(run.gold, gold - 10)
	assert_false(run.shop_offer.is_sold_out())
	assert_false(_stock(run).has(""))
	assert_eq(run.shop_free_reroll_used, free_used)
	assert_eq(run.shop_paid_rerolls, paid)


func test_refill_needs_gold() -> void:
	var run := _begun(1, 1000)
	for slot in 3:
		run.merchant_buy(slot)
	run.gold = 9
	assert_ne(run.merchant_refill(_pool()), "")
	assert_true(run.shop_offer.is_sold_out())
	assert_eq(run.gold, 9)


func test_leaving_returns_to_the_map_and_keeps_the_reroll_state_for_the_run() -> void:
	var run := _begun()
	run.merchant_reroll(_pool())
	run.merchant_reroll(_pool())
	assert_eq(run.finish_event(), "")

	assert_eq(run.phase, RunPhase.MAP)
	assert_null(run.shop_offer)
	assert_true(run.shop_free_reroll_used)
	assert_eq(run.shop_paid_rerolls, 1)
	assert_eq(run.next_reroll_price(), 15)


func test_the_state_survives_a_save_and_a_restore() -> void:
	var run := _begun()
	run.merchant_reroll(_pool())
	run.merchant_reroll(_pool())
	run.merchant_upgrade(run.deck[0].id, _pool())
	run.finish_event()

	var text: String = RunSave.write(run)
	var result: RunSaveLoad = RunSave.read(text, R.save_content())

	assert_eq(result.status, RunSaveStatus.LOADED, result.problem)
	assert_true(result.run.shop_free_reroll_used)
	assert_eq(result.run.shop_paid_rerolls, 1)
	assert_true(result.run.deck[0].is_upgraded)
	assert_eq(result.run.gold, run.gold)
	assert_eq(RunSave.write(result.run), text)


func test_restoring_rejects_an_impossible_reroll_state() -> void:
	var run := _begun()
	run.finish_event()
	var tree: Dictionary = StrictJson.parse(RunSave.write(run))["value"]
	tree["shopPaidRerolls"] = 2
	var result: RunSaveLoad = RunSave.read(StrictJson.stringify(tree), R.save_content())
	assert_eq(result.status, RunSaveStatus.CORRUPT)


func test_the_draw_takes_a_slot_count_and_the_same_seed_gives_the_same_stock() -> void:
	var pool := R.reward_pool()
	var random := DeterministicRandom.from_seed(5)
	var two: Array[String] = RewardRules.draw_candidates(RewardSource.MERCHANT, pool, [] as Array[String], CardStyle.POWER, random, 2)
	assert_eq(two.size(), 2)
	var again: Array[String] = RewardRules.draw_candidates(RewardSource.MERCHANT, pool, [] as Array[String], CardStyle.POWER, DeterministicRandom.from_seed(5), 2)
	assert_eq(two, again)
	assert_eq(RewardRules.draw_candidates(RewardSource.MERCHANT, pool, [] as Array[String], CardStyle.POWER, DeterministicRandom.from_seed(5)).size(), 3)
