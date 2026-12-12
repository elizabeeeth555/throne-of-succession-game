extends GutTest
## マップの生成と接続。

const R = preload("res://test/unit/core/run/run_test_support.gd")

const SEEDS: int = 200
const NORMAL_EVENTS: Array[int] = [MapNodeKind.CARD_ACQUISITION, MapNodeKind.MANA_WORKSHOP, MapNodeKind.INSCRIPTION_WORKSHOP]


func _kind(map: RunMap, row: int, lane: int = 0) -> int:
	return map.node_at(MapNodeId.new(row, lane)).kind


## 01から王戦までのすべての経路（マスの並び）。
func _paths(map: RunMap) -> Array:
	var result: Array = []
	_walk(map, null, [], result)
	return result


func _walk(map: RunMap, current: MapNodeId, path: Array, result: Array) -> void:
	var next: Array[MapNode] = map.next_of(current)
	if next.is_empty():
		result.append(path)
		return
	for node in next:
		var extended: Array = path.duplicate()
		extended.append(node)
		_walk(map, node.id, extended, result)


func test_the_map_has_13_nodes_and_the_king_battle_and_02_to_04_have_3_lanes_06_to_07_and_10_to_11_have_2() -> void:
	var map: RunMap = R.start().map

	var counts: Array = []
	for row in range(1, RunMap.KING_ROW + 1):
		counts.append(map.nodes.filter(func(n: MapNode) -> bool: return n.id.row == row).size())
	assert_eq(counts, [1, 3, 3, 3, 1, 2, 2, 1, 1, 2, 2, 1, 1, 1])


func test_fixed_nodes_have_the_same_kind_whatever_the_seed(seed_value: int = use_parameters([1, 2, 3])) -> void:
	var map: RunMap = R.start(seed_value).map

	assert_eq(_kind(map, 1), MapNodeKind.NORMAL_BATTLE)
	assert_eq([_kind(map, 2, 0), _kind(map, 2, 1), _kind(map, 2, 2)], [MapNodeKind.CARD_ACQUISITION, MapNodeKind.MANA_WORKSHOP, MapNodeKind.INSCRIPTION_WORKSHOP])
	for lane in 3:
		assert_eq(_kind(map, 4, lane), MapNodeKind.NORMAL_BATTLE)
	assert_eq([_kind(map, 6, 0), _kind(map, 6, 1)], [MapNodeKind.MANA_WORKSHOP, MapNodeKind.INSCRIPTION_WORKSHOP])
	assert_eq(_kind(map, 8), MapNodeKind.NORMAL_BATTLE)
	assert_eq(_kind(map, 9), MapNodeKind.MERCHANT)
	assert_eq([_kind(map, 10, 0), _kind(map, 10, 1)], [MapNodeKind.ELITE_BATTLE, MapNodeKind.HEALING_SPRING])
	assert_eq(_kind(map, 12), MapNodeKind.NORMAL_BATTLE)
	assert_eq(_kind(map, 13), MapNodeKind.KINGS_GATE)
	assert_eq(_kind(map, RunMap.KING_ROW), MapNodeKind.KING_BATTLE)


func test_the_drawn_nodes_are_normal_events_at_03_and_11_and_battle_or_normal_event_at_05_and_07_and_all_appear() -> void:
	var seen_05: Dictionary = {}
	var seen_03: Dictionary = {}
	for seed_value in range(1, SEEDS + 1):
		var map: RunMap = R.start(seed_value).map
		for node in map.nodes:
			if node.id.row == 3 or node.id.row == 11:
				assert_true(NORMAL_EVENTS.has(node.kind))
				seen_03[node.kind] = true
			if node.id.row == 5 or node.id.row == 7:
				assert_true(node.kind == MapNodeKind.NORMAL_BATTLE or NORMAL_EVENTS.has(node.kind), "%s：%d" % [node.id, node.kind])
				seen_05[node.kind] = true

	var expected_03: Array = NORMAL_EVENTS.duplicate()
	expected_03.sort()
	var expected_05: Array = NORMAL_EVENTS.duplicate()
	expected_05.append(MapNodeKind.NORMAL_BATTLE)
	expected_05.sort()
	var kinds_03: Array = seen_03.keys()
	kinds_03.sort()
	var kinds_05: Array = seen_05.keys()
	kinds_05.sort()
	assert_eq(kinds_03, expected_03)
	assert_eq(kinds_05, expected_05)


func test_every_route_passes_4_to_6_normal_battles_and_routes_with_4_and_with_6_are_both_generated() -> void:
	var counts: Dictionary = {}
	for seed_value in range(1, SEEDS + 1):
		var map: RunMap = R.start(seed_value).map
		for path in _paths(map):
			var battles: int = path.filter(func(n: MapNode) -> bool: return n.kind == MapNodeKind.NORMAL_BATTLE).size()
			assert_between(battles, 4, 6)
			counts[battles] = true

	var found: Array = counts.keys()
	found.sort()
	assert_eq(found, [4, 5, 6])


func test_every_route_passes_one_of_each_of_the_13_nodes_and_the_king_battle_and_the_healing_spring_is_only_on_the_branch_avoiding_the_elite() -> void:
	var map: RunMap = R.start().map

	var paths: Array = _paths(map)

	assert_eq(paths.size(), 3 * 2 * 2)
	var rows: Array = range(1, RunMap.KING_ROW + 1)
	for path in paths:
		assert_eq(path.map(func(n: MapNode) -> int: return n.id.row), rows)
		var has_elite: bool = path.any(func(n: MapNode) -> bool: return n.kind == MapNodeKind.ELITE_BATTLE)
		var has_spring: bool = path.any(func(n: MapNode) -> bool: return n.kind == MapNodeKind.HEALING_SPRING)
		assert_eq(has_elite, not has_spring)


func test_within_a_branch_only_the_next_node_of_the_chosen_lane_is_reachable_and_branches_merge_at_their_end() -> void:
	var map: RunMap = R.start().map
	var next := func(row: int, lane: int) -> Array: return R.node_keys(map.next_of(MapNodeId.new(row, lane)))

	assert_eq(R.node_keys(map.next_of(null)), ["01-0"])
	assert_eq(next.call(1, 0), ["02-0", "02-1", "02-2"])
	assert_eq(next.call(2, 1), ["03-1"])
	assert_eq(next.call(3, 2), ["04-2"])
	assert_eq(next.call(4, 1), ["05-0"])
	assert_eq(next.call(5, 0), ["06-0", "06-1"])
	assert_eq(next.call(6, 1), ["07-1"])
	assert_eq(next.call(7, 0), ["08-0"])
	assert_eq(next.call(9, 0), ["10-0", "10-1"])
	assert_eq(next.call(10, 1), ["11-1"])
	assert_eq(next.call(11, 0), ["12-0"])
	assert_eq(next.call(13, 0), ["%02d-0" % RunMap.KING_ROW])
	assert_true(next.call(RunMap.KING_ROW, 0).is_empty())


func test_the_elite_battles_enemy_is_chosen_from_the_candidates_at_generation_and_the_king_battles_enemy_is_the_king() -> void:
	var elites: Dictionary = {}
	for seed_value in range(1, SEEDS + 1):
		var map: RunMap = R.start(seed_value).map
		var elite: String = map.node_at(MapNodeId.new(10, 0)).enemy
		assert_ne(elite, "")
		elites[elite] = true
		assert_eq(map.node_at(MapNodeId.new(RunMap.KING_ROW, 0)).enemy, R.KING)
		for node in map.nodes:
			if node.kind != MapNodeKind.ELITE_BATTLE and node.kind != MapNodeKind.KING_BATTLE:
				assert_eq(node.enemy, "")

	var found: Array = elites.keys()
	found.sort()
	assert_eq(found, [R.ELITE_B, R.ELITE_A])


func test_a_position_not_in_the_map_cannot_be_obtained() -> void:
	var map: RunMap = R.start().map

	assert_null(map.node_at(MapNodeId.new(5, 1)))
	assert_true(map.next_of(MapNodeId.new(0, 0)).is_empty())
	assert_push_error_count(2)


func test_a_saved_node_list_is_accepted_only_if_it_has_a_shape_generate_can_make() -> void:
	var map: RunMap = R.start(4).map
	var nodes: Array[MapNode] = map.nodes.duplicate()

	assert_not_null(RunMap.restore(nodes, R.encounters()))
	assert_eq(RunMap.validate_nodes(nodes, R.encounters()), "")

	var missing: Array[MapNode] = nodes.slice(0, nodes.size() - 1)
	assert_ne(RunMap.validate_nodes(missing, R.encounters()), "")
	var wrong_kind: Array[MapNode] = nodes.duplicate()
	wrong_kind[wrong_kind.find(map.node_at(MapNodeId.new(9, 0)))] = MapNode.new(MapNodeId.new(9, 0), MapNodeKind.HEALING_SPRING)
	assert_ne(RunMap.validate_nodes(wrong_kind, R.encounters()), "")
	var wrong_enemy: Array[MapNode] = nodes.duplicate()
	wrong_enemy[wrong_enemy.find(map.node_at(MapNodeId.new(10, 0)))] = MapNode.new(MapNodeId.new(10, 0), MapNodeKind.ELITE_BATTLE, R.KING)
	assert_ne(RunMap.validate_nodes(wrong_enemy, R.encounters()), "")
	var duplicated: Array[MapNode] = nodes.duplicate()
	duplicated[1] = nodes[2]
	assert_ne(RunMap.validate_nodes(duplicated, R.encounters()), "")
	assert_null(RunMap.restore(missing, R.encounters()))
	assert_push_error_count(1)
