extends GutTest
## 王門の支度場（M4-SHOP-003）：行商人・泉・編成を同じ施設で繰り返し利用でき、商品・購入済み枠・泉の無料回復・有料価格の回数・リロール状態を保持する。
## 「王座の間へ進む」で王戦へ入り、以後支度場へは戻れない。王門の中は保存地点ではない。

const R = preload("res://test/unit/core/run/run_test_support.gd")


func _pool() -> RewardPool:
	return RewardPool.create(R.reward_pool()._commons, ["power_strike", "r_b", "r_c"] as Array[String])


## 王門の広間まで進める（途中のマスはすべて通過する）。
func _at_gate(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	while run.current == null or run.current.row < RunMap.LAST_ROW:
		R.move_next(run)
		if run.current.row < RunMap.LAST_ROW:
			R.clear(run)
	return run


func test_the_gate_is_a_hall_with_no_facility() -> void:
	var run := _at_gate()

	assert_true(run.is_kings_gate())
	assert_true(run.is_gate_hall())
	assert_eq(run.gate_facility, GateFacility.NONE)
	assert_false(run.is_merchant())
	assert_false(run.is_spring())
	assert_false(R.start().is_kings_gate())


func test_entering_a_facility_makes_it_the_merchant_or_the_spring() -> void:
	var run := _at_gate()

	assert_eq(run.enter_gate_facility(GateFacility.MERCHANT), "")
	assert_true(run.is_merchant())
	assert_false(run.is_gate_hall())
	assert_ne(run.enter_gate_facility(GateFacility.SPRING), "", "施設の中からは別の施設へ直接入れない")
	assert_eq(run.leave_gate_facility(), "")
	assert_true(run.is_gate_hall())
	assert_eq(run.enter_gate_facility(GateFacility.SPRING), "")
	assert_true(run.is_spring())


func test_only_the_hall_can_enter_and_only_a_real_facility() -> void:
	var run := _at_gate()

	assert_ne(run.enter_gate_facility(GateFacility.NONE), "")
	assert_ne(run.leave_gate_facility(), "", "広間からは出る施設がない")
	assert_ne(R.start().enter_gate_facility(GateFacility.MERCHANT), "")
	assert_ne(R.start().leave_gate_facility(), "")


func test_the_goods_and_sold_slots_are_kept_across_visits() -> void:
	var run := _at_gate()
	run.gold = 1000
	run.enter_gate_facility(GateFacility.MERCHANT)
	assert_eq(run.begin_merchant(_pool()), "")
	var stock: Array = run.shop_offer.slots.duplicate()
	assert_eq(run.merchant_buy(1), "")
	var after_buy: Array = run.shop_offer.slots.duplicate()
	assert_eq(after_buy[1], "")

	run.leave_gate_facility()
	run.enter_gate_facility(GateFacility.MERCHANT)
	assert_eq(run.begin_merchant(_pool()), "")

	assert_eq(run.shop_offer.slots, after_buy, "商品・購入済み枠は王門にいる間保持する（引き直さない）")
	assert_true(run.shop_offer.purchased[1])
	assert_eq(run.shop_offer.slots[0], stock[0])


func test_the_free_heal_happens_only_on_the_first_spring_visit() -> void:
	var run := _at_gate()
	run.hp = 10
	run.enter_gate_facility(GateFacility.SPRING)
	run.begin_spring()
	assert_eq(run.hp, 16)
	assert_false(run.spring_revisited)

	run.leave_gate_facility()
	run.enter_gate_facility(GateFacility.SPRING)
	run.begin_spring()

	assert_eq(run.hp, 16, "2回目の入場では無料回復しない")
	assert_true(run.spring_revisited)
	assert_eq(run.spring_free_healed, 6)


func test_prices_and_reroll_state_carry_over_between_visits() -> void:
	var run := _at_gate()
	run.gold = 1000
	run.hp = 5
	run.enter_gate_facility(GateFacility.MERCHANT)
	run.begin_merchant(_pool())
	assert_eq(run.merchant_reroll(_pool()), "")
	assert_true(run.shop_free_reroll_used)
	assert_eq(run.next_reroll_price(), 10)
	run.leave_gate_facility()

	run.enter_gate_facility(GateFacility.SPRING)
	run.begin_spring()
	assert_eq(run.spring_heal(), "")
	run.leave_gate_facility()
	run.enter_gate_facility(GateFacility.MERCHANT)
	run.begin_merchant(_pool())

	assert_eq(run.spring_paid_heals, 1)
	assert_eq(run.next_spring_price(), 30)
	assert_true(run.shop_free_reroll_used, "無料リロールは使用済みのまま")
	assert_eq(run.next_reroll_price(), 10)
	assert_eq(run.merchant_reroll(_pool()), "")
	assert_eq(run.shop_paid_rerolls, 1)
	assert_eq(run.next_reroll_price(), 15)


func test_the_deck_can_be_arranged_in_the_hall_only() -> void:
	var run := _at_gate()
	var first: int = run.deck[0].id
	var second: int = run.deck[1].id

	assert_eq(run.swap_cards(first, second), "")
	assert_eq(run.deck[0].id, second)

	run.enter_gate_facility(GateFacility.MERCHANT)
	assert_ne(run.swap_cards(first, second), "", "施設の中では編成できない")


func test_advancing_enters_the_king_battle_and_the_gate_cannot_be_reentered() -> void:
	var run := _at_gate()
	run.enter_gate_facility(GateFacility.SPRING)
	run.begin_spring()
	run.leave_gate_facility()

	assert_eq(run.advance_to_throne(R.encounters()), "")

	assert_eq(run.phase, RunPhase.BATTLE)
	assert_eq(run.current.row, RunMap.KING_ROW)
	assert_eq(run.current_encounter.enemy, R.KING)
	assert_eq(run.gate_facility, GateFacility.NONE)
	assert_null(run.shop_offer)
	assert_eq(run.spring_free_healed, -1)
	assert_false(run.is_kings_gate())
	assert_ne(run.enter_gate_facility(GateFacility.MERCHANT), "")
	assert_ne(run.advance_to_throne(R.encounters()), "")


func test_advancing_is_refused_inside_a_facility_and_elsewhere() -> void:
	var run := _at_gate()
	run.enter_gate_facility(GateFacility.MERCHANT)

	assert_ne(run.advance_to_throne(R.encounters()), "")
	assert_eq(run.phase, RunPhase.EVENT)
	assert_ne(R.start().advance_to_throne(R.encounters()), "")


func test_the_gate_is_not_a_save_point_and_adds_no_saved_state() -> void:
	var run := _at_gate()
	run.enter_gate_facility(GateFacility.MERCHANT)

	assert_eq(RunSave.action_for(run), RunSaveAction.KEEP)
	run.leave_gate_facility()
	assert_eq(RunSave.action_for(run), RunSaveAction.KEEP)
	run.advance_to_throne(R.encounters())
	assert_eq(RunSave.action_for(run), RunSaveAction.WRITE, "王戦の開始待ちは保存地点")


func test_a_king_battle_save_round_trips_after_the_gate() -> void:
	var run := _at_gate()
	run.gold = 123
	run.enter_gate_facility(GateFacility.MERCHANT)
	run.begin_merchant(_pool())
	run.merchant_reroll(_pool())
	run.leave_gate_facility()
	run.advance_to_throne(R.encounters())

	var result := RunSave.read(RunSave.write(run), R.save_content())

	assert_eq(result.status, RunSaveStatus.LOADED, result.problem)
	assert_eq(result.run.phase, RunPhase.BATTLE)
	assert_eq(result.run.gold, 123)
	assert_true(result.run.shop_free_reroll_used)
	assert_eq(result.run.current.row, RunMap.KING_ROW)
