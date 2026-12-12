extends GutTest
## マップ画面に出す、選べる次のマスと閉じたマス（現在地から接続された次マスのみ移動できる。選ばなかった枝は閉鎖し、後戻り不可）。

const R = preload("res://test/unit/core/run/run_test_support.gd")


func test_right_after_the_start_only_01_can_be_chosen_and_no_node_is_closed() -> void:
	var run: RunState = R.start()

	assert_eq(R.node_keys(run.choices), ["01-0"])
	for node in run.map.nodes:
		assert_false(run.is_closed(node.id))


func test_while_in_a_node_nothing_can_be_chosen_and_after_finishing_the_next_nodes_can() -> void:
	var run: RunState = R.start()
	R.move_next(run)

	assert_true(run.choices.is_empty())

	R.clear(run)

	assert_eq(R.node_keys(run.choices), ["02-0", "02-1", "02-2"])


func test_choosing_a_branch_closes_the_other_branches_and_passed_nodes_are_not_closed() -> void:
	var run: RunState = R.start()
	R.move_next(run)
	R.clear(run)
	R.move_next(run, 1)

	assert_false(run.is_closed(R.id(1)))
	assert_false(run.is_closed(R.id(2, 1)))
	assert_true(run.is_closed(R.id(2, 0)))
	assert_true(run.is_closed(R.id(2, 2)))
	assert_true(run.is_closed(R.id(3, 0)))
	assert_false(run.is_closed(R.id(3, 1)))
	assert_true(run.is_closed(R.id(4, 2)))
	assert_false(run.is_closed(R.id(5)))
	assert_false(run.is_closed(R.id(RunMap.KING_ROW)))


func test_after_a_merge_the_branches_open_and_the_unchosen_branch_of_the_earlier_split_stays_closed() -> void:
	var run: RunState = R.start()
	for row in range(1, 6):
		R.move_next(run)
		R.clear(run)

	assert_eq(R.node_keys(run.choices), ["06-0", "06-1"])
	assert_false(run.is_closed(R.id(6, 1)))
	assert_true(run.is_closed(R.id(3, 2)))


func test_reachability_is_judged_by_following_the_connections() -> void:
	var map: RunMap = R.start().map

	assert_true(map.can_reach(null, R.id(1)))
	assert_true(map.can_reach(null, R.id(RunMap.KING_ROW)))
	assert_true(map.can_reach(R.id(2, 0), R.id(4, 0)))
	assert_false(map.can_reach(R.id(2, 0), R.id(4, 1)))
	assert_false(map.can_reach(R.id(4, 0), R.id(2, 0)))
	assert_false(map.can_reach(R.id(4, 0), R.id(4, 0)))
	assert_false(map.can_reach(R.id(RunMap.KING_ROW), R.id(1)))
	assert_false(map.can_reach(null, R.id(2, 5)))
	assert_push_error_count(1)
