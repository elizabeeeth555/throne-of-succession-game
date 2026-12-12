extends GutTest
## 王門の支度場から王戦へ進む通し。王との戦闘そのもの（強さ・決着の確認）は王の定義を持つ content の移植で扱う。

const R = preload("res://test/unit/core/run/run_test_support.gd")


## 王門の支度場に入った状態のラン（戦闘はHPを減らさずに勝つ）。
func _at_kings_gate(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	while run.current == null or run.current.row != RunMap.LAST_ROW:
		if run.phase != RunPhase.MAP:
			R.clear(run)
		R.move_next(run)
	assert_eq(run.map.node_at(run.current).kind, MapNodeKind.KINGS_GATE)
	assert_eq(run.phase, RunPhase.EVENT)
	return run


func test_after_finishing_the_gate_the_next_is_only_the_king_battle_and_entering_it_starts_the_fight_with_the_king() -> void:
	var run: RunState = _at_kings_gate()

	run.finish_event()

	assert_eq(run.choices.size(), 1)
	var king: MapNode = run.choices[0]
	assert_eq(king.kind, MapNodeKind.KING_BATTLE)

	assert_eq(run.move_to(king.id, R.encounters()), "")

	assert_eq(run.phase, RunPhase.BATTLE)
	assert_eq(run.current_encounter.enemy, R.KING)


func test_once_the_run_ends_nothing_can_be_chosen_and_later_operations_are_refused() -> void:
	var run: RunState = _at_kings_gate()
	run.finish_event()
	run.move_to(run.choices[0].id, R.encounters())
	run.add_play_time(RunState.TICKS_PER_SECOND)

	assert_eq(run.finish_battle_hp(12, 0), "")

	assert_eq(run.phase, RunPhase.ENDED)
	assert_eq(run.outcome, RunOutcome.VICTORY)
	assert_true(run.choices.is_empty())
	assert_eq(run.play_time_ticks, RunState.TICKS_PER_SECOND)
	assert_ne(run.add_play_time(RunState.TICKS_PER_SECOND), "")
	assert_ne(run.retire(), "")
