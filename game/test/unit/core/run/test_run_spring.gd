extends GutTest
## 治癒の泉（M4-SHOP-002）：入場時の無料HP+6（最大40・一度だけ）・有料HP+5（20/30/45/65…、回数上限なし、成功時のみ加算、満タン・通貨不足は無効）・退場・保存。

const R = preload("res://test/unit/core/run/run_test_support.gd")


func _at_spring(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	while true:
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == MapNodeKind.HEALING_SPRING:
				node = candidate
		R.move_next(run, node.id.lane)
		if node.kind == MapNodeKind.HEALING_SPRING:
			return run
		R.clear(run)
	return run


func _begun(hp: int = 20, gold: int = 1000) -> RunState:
	var run := _at_spring()
	run.hp = hp
	run.gold = gold
	assert_eq(run.begin_spring(), "")
	return run


func test_the_spring_is_recognised_only_on_its_node() -> void:
	assert_true(_at_spring().is_spring())
	assert_false(R.start().is_spring())
	assert_ne(R.start().begin_spring(), "")
	assert_ne(R.start().spring_heal(), "")


func test_entering_heals_6_once_and_remembers_the_actual_amount() -> void:
	var run := _at_spring()
	run.hp = 20
	assert_eq(run.spring_free_healed, -1)

	assert_eq(run.begin_spring(), "")
	assert_eq(run.hp, 26)
	assert_eq(run.spring_free_healed, 6)
	run.begin_spring()
	assert_eq(run.hp, 26, "入場済みなら二重に回復しない")
	assert_eq(run.spring_free_healed, 6)


func test_the_free_heal_is_capped_at_the_max_hp() -> void:
	var run := _at_spring()
	run.hp = 37
	run.begin_spring()

	assert_eq(run.hp, 40)
	assert_eq(run.spring_free_healed, 3)


func test_the_free_heal_at_full_hp_heals_nothing() -> void:
	var run := _at_spring()
	run.hp = 40
	run.begin_spring()

	assert_eq(run.hp, 40)
	assert_eq(run.spring_free_healed, 0)


func test_paid_heals_cost_20_30_45_65_and_heal_5_each() -> void:
	var run := _begun(1, 1000)
	var gold: int = 1000
	for price in [20, 30, 45, 65]:
		assert_eq(run.next_spring_price(), price)
		run.hp = 10
		assert_eq(run.spring_heal(), "")
		assert_eq(run.hp, 15)
		gold -= price
		assert_eq(run.gold, gold)
	assert_eq(run.spring_paid_heals, 4)
	assert_eq(run.next_spring_price(), 90)


func test_a_paid_heal_is_capped_at_40_but_still_costs() -> void:
	var run := _begun(20, 100)
	run.hp = 38

	assert_eq(run.spring_heal(), "")
	assert_eq(run.hp, 40)
	assert_eq(run.gold, 80)
	assert_eq(run.spring_paid_heals, 1)


func test_a_full_hp_blocks_the_paid_heal_without_changes() -> void:
	var run := _begun(40, 100)

	assert_ne(run.spring_heal(), "")
	assert_eq(run.gold, 100)
	assert_eq(run.spring_paid_heals, 0)


func test_too_little_gold_blocks_the_paid_heal_without_changes() -> void:
	var run := _begun(20, 19)

	assert_ne(run.spring_heal(), "")
	assert_eq(run.hp, 26)
	assert_eq(run.gold, 19)
	assert_eq(run.spring_paid_heals, 0, "失敗では回数を進めない")
	run.gold = 20
	assert_eq(run.spring_heal(), "")


func test_there_is_no_limit_on_the_paid_heal_count() -> void:
	var run := _begun(20, 1_000_000)
	for i in 30:
		run.hp = 1
		assert_eq(run.spring_heal(), "")
	assert_eq(run.spring_paid_heals, 30)


func test_the_paid_heal_requires_entering_first() -> void:
	var run := _at_spring()
	run.hp = 10
	run.gold = 100

	assert_ne(run.spring_heal(), "")
	assert_eq(run.hp, 10)


func test_leaving_resets_the_visit_but_keeps_the_paid_count_across_facilities() -> void:
	var run := _begun(10, 1000)
	run.hp = 10
	run.spring_heal()
	assert_eq(run.spring_paid_heals, 1)

	assert_eq(run.finish_event(), "")
	assert_eq(run.spring_free_healed, -1)
	assert_eq(run.spring_paid_heals, 1)
	assert_eq(run.next_spring_price(), 30, "別の泉でも続きの価格")


func test_the_paid_count_is_independent_of_the_merchant_reroll_count() -> void:
	var run := _begun()
	run.hp = 10
	run.spring_heal()

	assert_eq(run.shop_paid_rerolls, 0)
	assert_eq(run.next_reroll_price(), 0)
