extends GutTest
## 戦闘の写し（敵の行動の選び方が共通の状態遷移で仮に使ってみるためのもの）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const P = preload("res://test/unit/core/combat/pending_effect_test_support.gd")


func _mid_turn(random: RandomSource = null) -> Battle:
	var pending: Array[PendingEffect] = [P.TestPending.new("watch")]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({
		"barrier": 3,
		"available": [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW],
		"carried": [ManaColor.RED],
		"used": [S.red2_damage14.id],
		"bag_contents": [ManaColor.BLUE, ManaColor.YELLOW],
		"pending_effects": pending,
	})
	builder.enemy = Builder.CombatantState.new({"hp": 30, "pool": [ManaColor.BLUE]})
	builder.random = random if random != null else S.ScriptedRandom.new()
	return builder.build()


func test_the_forked_battle_has_the_same_state_as_the_original() -> void:
	var battle: Battle = _mid_turn()
	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))

	var fork: Battle = battle.fork(S.ScriptedRandom.new())

	assert_eq(S.snapshot(fork), S.snapshot(battle))
	assert_eq(fork.hero.turn_record.barrier_gained, battle.hero.turn_record.barrier_gained)
	assert_eq(fork.hero.pending_effects.size(), battle.hero.pending_effects.size())
	assert_eq(S.ids_of(fork.enemy.pool), S.ids_of(battle.enemy.pool))


func test_operating_the_fork_leaves_the_original_and_vice_versa() -> void:
	var battle: Battle = _mid_turn()
	var before: String = S.snapshot(battle)
	var fork: Battle = battle.fork(S.ScriptedRandom.new())

	fork.play(PlayRequest.new(S.red1_damage6.id, S.ids(fork, [ManaColor.RED])))
	fork.end_turn([])

	assert_eq(S.snapshot(battle), before)
	assert_eq(battle.hero.pending_effects.size(), 1)

	var fork_after: String = S.snapshot(fork)
	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))
	assert_eq(S.snapshot(fork), fork_after)


func test_the_fork_draws_with_the_given_random_and_does_not_advance_the_originals() -> void:
	var original := S.ScriptedRandom.new()
	var battle: Battle = _mid_turn(original)
	var fork_random := S.ScriptedRandom.new()
	var fork: Battle = battle.fork(fork_random)

	fork.end_turn([])

	assert_eq(original.calls, 0)
	assert_eq(fork_random.calls, S.DRAW_COUNT)


func test_mana_ids_drawn_in_the_fork_do_not_overlap_the_originals() -> void:
	var battle: Battle = _mid_turn()
	var ids: Array = S.ids_of(battle.hero.available_mana) + S.ids_of(battle.enemy.pool)
	var fork: Battle = battle.fork(S.ScriptedRandom.new())

	fork.end_turn([])

	for mana in fork.enemy.available_mana:
		if not mana.is_carried:
			assert_false(ids.has(mana.id), "ID %d が重なっている" % mana.id)


func test_forking_a_decided_battle_gives_a_decided_fork() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED]})
	builder.enemy = Builder.CombatantState.new({"hp": 6})
	var battle: Battle = builder.build()
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	var fork: Battle = battle.fork(S.ScriptedRandom.new())

	assert_eq(fork.winner, Side.HERO)
