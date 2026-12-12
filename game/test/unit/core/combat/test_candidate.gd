extends GutTest
## 候補の提示と確定（確定してから消費する。ランダム候補はモーダル開閉だけで引き直せない）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


## テスト用の候補を出す効果：乱数で色の候補（ManaColor の整数）を count 個作り、選んだ候補の番号（int の選択）＋1のバリアを得る。
## 解決したときに受け取った候補を記録する。
class PickColorEffect extends CardEffect:
	var _count: int
	var resolved: Array = []
	var create_calls: int = 0

	func _init(count: int) -> void:
		_count = count

	func is_candidate_effect() -> bool:
		return true

	func create_candidates(_usage: Usage, random: RandomSource) -> Array:
		create_calls += 1
		var result: Array = []
		for i in _count:
			result.append(random.next_below(3))
		return result

	func find_error(usage: Usage) -> String:
		if typeof(usage.choice) != TYPE_INT:
			return "候補の番号を選んでください。"
		if usage.choice >= 0 and usage.choice < usage.candidates.size():
			return ""
		return "候補にない番号です。"

	func resolve(usage: Usage, context: EffectContext) -> void:
		resolved.append(usage.candidates)
		context.gain_barrier(usage.choice + 1)


## 作るたびに違う候補を返す（同じ乱数の状態から同じ候補を返さない）、誤った実装の効果。乱数は進める。
class UnstableCandidateEffect extends CardEffect:
	var _calls: int = 0

	func is_candidate_effect() -> bool:
		return true

	func create_candidates(_usage: Usage, random: RandomSource) -> Array:
		random.next_below(3)
		var result: Array = [_calls % 3]
		_calls += 1
		return result


func _create(effect: CardEffect, seed_value: int = 1) -> Dictionary:
	var random := DeterministicRandom.from_seed(seed_value)
	var created: Dictionary = S.create_with_effect(effect, null, random)
	return {"battle": created["battle"], "card": created["card"], "random": random}


func _request(battle: Battle, card: CardInstance, choice: Variant = null) -> PlayRequest:
	return PlayRequest.new(card.id, S.ids(battle, [ManaColor.RED]), choice)


# 戦闘の乱数と同じ状態の別の乱数で作った、期待する候補。
func _expected(random: DeterministicRandom, count: int) -> Array:
	var copy := DeterministicRandom.from_state(random.get_state())
	var result: Array = []
	for i in count:
		result.append(copy.next_below(3))
	return result


func test_preview_changes_neither_state_nor_random_and_gives_the_same_candidates_every_time() -> void:
	var c: Dictionary = _create(PickColorEffect.new(3))
	var battle: Battle = c["battle"]
	var random: DeterministicRandom = c["random"]
	var before: String = S.snapshot(battle)
	var random_before: RandomState = random.get_state()

	var first: Array = battle.preview_candidates(_request(battle, c["card"]))
	var second: Array = battle.preview_candidates(_request(battle, c["card"]))

	assert_eq(first, _expected(random, 3))
	assert_eq(first, second)
	assert_eq(S.snapshot(battle), before)
	assert_true(random_before.equals(random.get_state()))


func test_legality_check_makes_candidates_without_changing_state_or_random() -> void:
	var c: Dictionary = _create(PickColorEffect.new(3))
	var battle: Battle = c["battle"]
	var random: DeterministicRandom = c["random"]
	var before: String = S.snapshot(battle)
	var random_before: RandomState = random.get_state()

	assert_true(battle.can_play(_request(battle, c["card"], 2)))
	assert_false(battle.can_play(_request(battle, c["card"], 3)))
	assert_false(battle.can_play(_request(battle, c["card"])))

	assert_eq(S.snapshot(battle), before)
	assert_true(random_before.equals(random.get_state()))


func test_confirming_resolves_with_the_previewed_candidates_and_advances_random_by_one_candidate_set() -> void:
	var effect := PickColorEffect.new(3)
	var c: Dictionary = _create(effect)
	var battle: Battle = c["battle"]
	var random: DeterministicRandom = c["random"]
	var preview: Array = battle.preview_candidates(_request(battle, c["card"]))
	var advanced := DeterministicRandom.from_state(random.get_state())
	for i in 3:
		advanced.next_below(3)

	battle.play(_request(battle, c["card"], 1))

	assert_eq(effect.resolved.size(), 1)
	assert_eq(effect.resolved[0], preview)
	assert_eq(battle.hero.barrier, 2)
	assert_true(advanced.get_state().equals(random.get_state()))


func test_a_choice_not_among_the_candidates_cannot_be_used_and_consumes_nothing() -> void:
	var c: Dictionary = _create(PickColorEffect.new(2))
	var battle: Battle = c["battle"]
	var random: DeterministicRandom = c["random"]
	var before: String = S.snapshot(battle)
	var random_before: RandomState = random.get_state()

	assert_false(battle.play(_request(battle, c["card"], 2)).is_ok())

	assert_eq(S.snapshot(battle), before)
	assert_true(random_before.equals(random.get_state()))


# 「モーダル開閉だけで引き直せない」は、同じ状態で候補を固定するという意味。
# 提示の後に別の操作で乱数を消費したら、候補が変わるのはその範囲内。
func test_candidates_may_change_if_the_random_state_changed() -> void:
	var c: Dictionary = _create(PickColorEffect.new(5))
	var battle: Battle = c["battle"]
	var random: DeterministicRandom = c["random"]
	battle.preview_candidates(_request(battle, c["card"]))
	random.next_below(100)

	assert_eq(battle.preview_candidates(_request(battle, c["card"])), _expected(random, 5))


func test_a_preview_request_with_a_choice_is_an_error() -> void:
	var c: Dictionary = _create(PickColorEffect.new(2))
	var battle: Battle = c["battle"]

	battle.preview_candidates(_request(battle, c["card"], 0))

	assert_push_error_count(1)


func test_no_candidates_are_presented_for_requests_that_fail_the_common_check() -> void:
	var c: Dictionary = _create(PickColorEffect.new(2))
	var battle: Battle = c["battle"]
	var random: DeterministicRandom = c["random"]
	var random_before: RandomState = random.get_state()

	battle.preview_candidates(PlayRequest.new(c["card"].id, []))
	battle.play(_request(battle, c["card"], 0))
	var after_play: RandomState = random.get_state()
	battle.preview_candidates(PlayRequest.new(c["card"].id, []))

	assert_push_error_count(2)
	assert_false(random_before.equals(after_play))
	assert_true(after_play.equals(random.get_state()))


func test_a_card_that_gives_no_candidates_cannot_be_previewed() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED]})
	builder.random = DeterministicRandom.from_seed(1)
	var battle: Battle = builder.build()

	battle.preview_candidates(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_push_error_count(1)


# 状態を取り出せない乱数では、乱数を進めずに候補を作れない。
func test_with_a_random_whose_state_cannot_be_taken_a_candidate_card_can_be_neither_checked_nor_previewed() -> void:
	var random := S.ScriptedRandom.new()
	var created: Dictionary = S.create_with_effect(PickColorEffect.new(2), null, random)
	var battle: Battle = created["battle"]

	battle.preview_candidates(_request(battle, created["card"]))
	assert_false(battle.can_play(_request(battle, created["card"], 0)))

	assert_push_error_count(1)
	assert_eq(random.calls, 0)


# すべて合法と確定してから消費する。候補の作り直しは支払いの前に行い、失敗したら乱数も戻す。
func test_if_the_candidates_made_again_at_confirmation_differ_from_the_preview_nothing_is_consumed_and_random_does_not_advance() -> void:
	var c: Dictionary = _create(UnstableCandidateEffect.new())
	var battle: Battle = c["battle"]
	var random: DeterministicRandom = c["random"]
	var stages: Array[int] = []
	battle.stage_starting.connect(func(stage: int) -> void: stages.append(stage))
	var before: String = S.snapshot(battle)
	var random_before: RandomState = random.get_state()

	assert_false(battle.play(_request(battle, c["card"])).is_ok())

	assert_true(stages.is_empty())
	assert_eq(S.snapshot(battle), before)
	assert_true(random_before.equals(random.get_state()))
