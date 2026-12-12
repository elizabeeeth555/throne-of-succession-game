extends GutTest
## 戦闘での乱数の消費順と、状態の取り出し・戻し（乱数状態の復元の土台）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")


## 手番の陣営の操作を1つ進める。使える最初のカードを使い、なければ未使用の当ターン抽選分を前から最大2個保存して自ターンを終える。
## 判定（Battle.can_play）を何度も呼ぶので、判定が乱数を進めないことも同時に確かめられる。
func _step(battle: Battle) -> void:
	if S.try_play_first_playable(battle):
		return
	var save: Array[int] = []
	for mana in battle.active.available_mana:
		if not mana.is_carried and save.size() < S.MAX_POOL_SIZE:
			save.append(mana.id)
	battle.end_turn(save)


## 決着まで進め、各操作の後の状態を返す。
func _play_to_end(battle: Battle) -> Array:
	var snapshots: Array = [S.snapshot(battle)]
	var step: int = 0
	while step < 500 and not battle.is_over():
		step += 1
		_step(battle)
		snapshots.append(S.snapshot(battle))
	assert_true(battle.is_over())
	return snapshots


func test_the_same_seed_and_the_same_operations_give_the_same_battle() -> void:
	for seed_value in range(1, 11):
		var first: Array = _play_to_end(S.create([], [], S.HP, S.HP, DeterministicRandom.from_seed(seed_value)))
		var second: Array = _play_to_end(S.create([], [], S.HP, S.HP, DeterministicRandom.from_seed(seed_value)))
		assert_eq(first, second)


func test_restoring_the_state_taken_before_the_start_replays_the_same_battle() -> void:
	var random := DeterministicRandom.from_seed(99)
	var saved: RandomState = random.get_state()
	var first: Array = _play_to_end(S.create([], [], S.HP, S.HP, random))

	random.restore(saved)
	var second: Array = _play_to_end(S.create([], [], S.HP, S.HP, random))

	assert_eq(first, second)


# 戦闘の途中で乱数の状態を取り出し、別の使い方で乱数を進めてから戻しても、戦闘の続きは変わらない。
func test_restoring_the_state_taken_midway_does_not_change_the_rest_of_the_battle() -> void:
	var reference: Battle = S.create([], [], S.HP, S.HP, DeterministicRandom.from_seed(7))
	var random := DeterministicRandom.from_seed(7)
	var battle: Battle = S.create([], [], S.HP, S.HP, random)
	for i in 6:
		_step(reference)
		_step(battle)
	var saved: RandomState = random.get_state()
	for i in 50:
		random.next_below(9)

	random.restore(saved)

	assert_eq(_play_to_end(reference), _play_to_end(battle))


# 消費するのは自ターン開始の抽選だけ（今のカードは乱数を使わない）。1回の抽選で袋から1個ずつ、抽選数ぶん引く。
func test_random_advances_only_at_turn_start_draws_by_the_draw_count() -> void:
	var random := S.ScriptedRandom.new()
	var battle: Battle = S.create([], [], S.HP, S.HP, random)
	assert_eq(random.calls, S.DRAW_COUNT)

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))
	assert_eq(random.calls, S.DRAW_COUNT)
	battle.end_turn([])

	assert_eq(random.calls, S.DRAW_COUNT * 2)


func test_different_seeds_can_give_different_draws() -> void:
	var draws: Dictionary = {}
	for seed_value in range(1, 11):
		var battle: Battle = S.create([], [], S.HP, S.HP, DeterministicRandom.from_seed(seed_value))
		draws[str(S.colors_of(battle.hero.available_mana))] = true

	assert_true(draws.size() > 1)
