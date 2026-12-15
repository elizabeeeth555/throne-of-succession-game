extends GutTest
## 戦闘の勝利報酬・カード獲得イベント・獲得／交換／見送り（M4-REWARD-001）と、獲得後の保存・復元。

const R = preload("res://test/unit/core/run/run_test_support.gd")


## 指定した種類のマスに入るまで、戦闘は勝って報酬を見送り、イベントは通過して進める。入った状態（イベント・戦闘の開始前）で返す。
func _enter_kind(run: RunState, kind: int) -> void:
	while true:
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == kind:
				node = candidate
		R.move_next(run, node.id.lane)
		if node.kind == kind:
			return
		R.clear(run)


func _win(run: RunState, pool: RewardPool = R.reward_pool(), hp: int = 30) -> void:
	assert_eq(run.finish_battle_hp(hp, 0, pool), "")


## 報酬で1枚獲得できる状態（通常戦に勝った直後）にする。
func _at_reward(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	R.move_next(run)
	_win(run)
	return run


func _fill_to_limit(run: RunState) -> void:
	# 通常戦に勝って獲得することを繰り返し、所持カードを上限の9枚にする。
	while run.card_count() < RewardRules.MAX_CARDS:
		if run.phase == RunPhase.MAP:
			R.move_next(run)
			if run.phase == RunPhase.BATTLE:
				_win(run)
			else:
				R.clear(run)
				continue
		if run.phase == RunPhase.REWARD and not run.reward_offer.cards.is_empty():
			assert_eq(run.claim_reward(0), "")
		elif run.phase == RunPhase.REWARD:
			assert_eq(run.skip_reward(), "")


func test_winning_a_normal_battle_gives_20_gold_and_a_three_card_offer() -> void:
	var run: RunState = R.start()
	R.move_next(run)

	_win(run)

	assert_eq(run.phase, RunPhase.REWARD)
	assert_eq(run.gold, 20)
	assert_eq(run.hp, 32)
	assert_eq(run.defeated, 1)
	assert_eq(run.reward_offer.source, RewardSource.NORMAL_BATTLE)
	assert_eq(run.reward_offer.gold, 20)
	assert_eq(run.reward_offer.cards.size(), 3)


func test_winning_an_elite_battle_gives_35_gold() -> void:
	var run: RunState = R.start()
	_enter_kind(run, MapNodeKind.ELITE_BATTLE)
	var gold_before: int = run.gold

	_win(run)

	assert_eq(run.gold, gold_before + 35)
	assert_eq(run.reward_offer.source, RewardSource.ELITE_BATTLE)
	assert_eq(run.reward_offer.gold, 35)


func test_the_king_battle_gives_no_reward_and_ends_the_run() -> void:
	var run: RunState = R.start()
	while run.current == null or run.current.row != RunMap.KING_ROW:
		if run.phase != RunPhase.MAP:
			R.clear(run)
		R.move_next(run)
	var gold_before: int = run.gold

	_win(run)

	assert_eq(run.phase, RunPhase.ENDED)
	assert_eq(run.gold, gold_before)
	assert_null(run.reward_offer)


func test_a_defeat_gives_no_reward() -> void:
	var run: RunState = R.start()
	R.move_next(run)

	assert_eq(run.finish_battle_hp(0, 5, R.reward_pool()), "")

	assert_eq(run.phase, RunPhase.ENDED)
	assert_eq(run.gold, 0)
	assert_null(run.reward_offer)


func test_without_a_pool_the_offer_is_empty_and_can_only_be_skipped() -> void:
	var run: RunState = R.start()
	R.move_next(run)

	assert_eq(run.finish_battle_hp(30, 0), "")

	assert_eq(run.gold, 20)
	assert_true(run.reward_offer.cards.is_empty())
	assert_ne(run.claim_reward(0), "")
	assert_eq(run.skip_reward(), "")
	assert_eq(run.phase, RunPhase.MAP)


func test_the_offer_is_the_same_for_the_same_seed_and_the_random_state_advances() -> void:
	var a: RunState = _at_reward(5)
	var b: RunState = _at_reward(5)
	var c: RunState = _at_reward(6)

	assert_eq(a.reward_offer.cards, b.reward_offer.cards)
	assert_true(a.random_state.equals(b.random_state))
	assert_false(a.random_state.equals(c.random_state))


func test_the_offer_excludes_cards_already_owned_twice() -> void:
	# 初期デッキの基本攻撃は2枚所持。候補の母集団に含めても、2枚所持済みなので出ない。
	var pool: RewardPool = RewardPool.create({CardStyle.POWER: ["basic_attack", "x_1", "x_2", "x_3"], CardStyle.GUARD: [], CardStyle.TECHNIQUE: []},
		[] as Array[String])
	for i in 30:
		var fresh: RunState = R.start(i + 1)
		R.move_next(fresh)
		_win(fresh, pool)
		assert_false(fresh.reward_offer.cards.has("basic_attack"))


func test_claiming_below_the_limit_adds_an_unupgraded_card_to_the_reserve_with_a_new_id() -> void:
	var run: RunState = _at_reward()
	var chosen: String = run.reward_offer.cards[1]

	assert_false(run.needs_exchange())
	assert_eq(run.claim_reward(1), "")

	assert_eq(run.phase, RunPhase.MAP)
	assert_null(run.reward_offer)
	assert_eq(run.reserve.size(), 1)
	assert_eq(run.reserve[0].card, chosen)
	assert_false(run.reserve[0].is_upgraded)
	assert_eq(run.reserve[0].id, 6)
	assert_eq(run.next_card_id, 7)
	assert_eq(run.deck.size(), StarterKit.DECK_SIZE)
	assert_eq(run.card_count(), 6)


func test_skipping_keeps_the_cards_and_the_gold_and_returns_to_the_map() -> void:
	var run: RunState = _at_reward()

	assert_eq(run.skip_reward(), "")

	assert_eq(run.phase, RunPhase.MAP)
	assert_null(run.reward_offer)
	assert_eq(run.gold, 20)
	assert_eq(run.card_count(), 5)
	assert_eq(run.next_card_id, 6)


func test_claiming_with_a_bad_index_or_outside_a_reward_changes_nothing() -> void:
	var run: RunState = _at_reward()

	assert_ne(run.claim_reward(-1), "")
	assert_ne(run.claim_reward(3), "")
	assert_ne(run.claim_reward(0, 1), "")
	assert_eq(run.phase, RunPhase.REWARD)
	assert_eq(run.card_count(), 5)

	run.skip_reward()
	assert_ne(run.claim_reward(0), "")
	assert_ne(run.skip_reward(), "")
	assert_eq(run.card_count(), 5)


func test_at_the_limit_a_card_is_swapped_into_the_place_of_a_chosen_card_and_the_old_card_is_gone() -> void:
	var run: RunState = R.start(3)
	_fill_to_limit(run)
	assert_true(run.needs_exchange())
	R.move_next(run)
	while run.phase != RunPhase.BATTLE:
		R.clear(run)
		R.move_next(run)
	_win(run)
	var chosen: String = run.reward_offer.cards[0]
	var old: RunCard = run.reserve[1]
	var next_id: int = run.next_card_id

	assert_ne(run.claim_reward(0), "", "交換するカードの指定がないと獲得できない")
	assert_ne(run.claim_reward(0, 9999), "")
	assert_eq(run.phase, RunPhase.REWARD)
	assert_eq(run.claim_reward(0, old.id), "")

	assert_eq(run.phase, RunPhase.MAP)
	assert_eq(run.card_count(), RewardRules.MAX_CARDS)
	assert_eq(run.reserve[1].card, chosen)
	assert_eq(run.reserve[1].id, next_id)
	assert_eq(run.next_card_id, next_id + 1)
	assert_false(run.reserve.any(func(c: RunCard) -> bool: return c.id == old.id))


func test_at_the_limit_a_deck_card_can_be_swapped_and_keeps_its_position_in_the_deck() -> void:
	var run: RunState = R.start(3)
	_fill_to_limit(run)
	R.move_next(run)
	while run.phase != RunPhase.BATTLE:
		R.clear(run)
		R.move_next(run)
	_win(run)
	var chosen: String = run.reward_offer.cards[2]
	var target: RunCard = run.deck[3]

	assert_eq(run.claim_reward(2, target.id), "")

	assert_eq(run.deck.size(), StarterKit.DECK_SIZE)
	assert_eq(run.deck[3].card, chosen)
	assert_ne(run.deck[3].id, target.id)
	assert_eq(run.deck[0].id, 1)


func test_cancelling_the_exchange_keeps_the_offer_and_the_cards() -> void:
	var run: RunState = R.start(3)
	_fill_to_limit(run)
	R.move_next(run)
	while run.phase != RunPhase.BATTLE:
		R.clear(run)
		R.move_next(run)
	_win(run)
	var offer: Array[String] = run.reward_offer.cards
	var ids: Array = (run.deck + run.reserve).map(func(c: RunCard) -> int: return c.id)

	# 交換先を指定せずに確定しようとしても（キャンセルと同じ）、提示・所持カードは変わらない。
	assert_ne(run.claim_reward(1), "")

	assert_eq(run.reward_offer.cards, offer)
	assert_eq((run.deck + run.reserve).map(func(c: RunCard) -> int: return c.id), ids)
	assert_eq(run.phase, RunPhase.REWARD)


func test_a_card_event_has_no_offer_until_a_style_is_chosen_and_then_the_style_cannot_change() -> void:
	var run: RunState = R.start(2)
	_enter_kind(run, MapNodeKind.CARD_ACQUISITION)

	assert_true(run.is_card_event())
	assert_null(run.reward_offer)
	assert_ne(run.choose_event_style(CardStyle.COMMON, R.reward_pool()), "")
	assert_ne(run.choose_event_style(CardStyle.GUARD, null), "")
	assert_null(run.reward_offer)

	assert_eq(run.choose_event_style(CardStyle.GUARD, R.reward_pool()), "")

	assert_eq(run.reward_offer.source, RewardSource.CARD_EVENT)
	assert_eq(run.reward_offer.style, CardStyle.GUARD)
	assert_eq(run.reward_offer.gold, 0)
	assert_eq(run.reward_offer.cards.size(), 3)
	var offer: Array[String] = run.reward_offer.cards
	assert_ne(run.choose_event_style(CardStyle.POWER, R.reward_pool()), "")
	assert_eq(run.reward_offer.cards, offer)
	assert_eq(run.reward_offer.style, CardStyle.GUARD)


func test_a_card_event_can_be_claimed_or_skipped_and_returns_to_the_map() -> void:
	var claimed: RunState = R.start(2)
	_enter_kind(claimed, MapNodeKind.CARD_ACQUISITION)
	claimed.choose_event_style(CardStyle.POWER, R.reward_pool())
	var chosen: String = claimed.reward_offer.cards[0]
	var gold_before: int = claimed.gold

	assert_eq(claimed.claim_reward(0), "")

	assert_eq(claimed.phase, RunPhase.MAP)
	assert_eq(claimed.reserve[0].card, chosen)
	assert_eq(claimed.gold, gold_before)

	var skipped: RunState = R.start(2)
	_enter_kind(skipped, MapNodeKind.CARD_ACQUISITION)
	skipped.choose_event_style(CardStyle.POWER, R.reward_pool())
	assert_eq(skipped.skip_reward(), "")
	assert_eq(skipped.phase, RunPhase.MAP)
	assert_eq(skipped.card_count(), 5)

	var before_choosing: RunState = R.start(2)
	_enter_kind(before_choosing, MapNodeKind.CARD_ACQUISITION)
	assert_ne(before_choosing.claim_reward(0), "")
	assert_eq(before_choosing.skip_reward(), "")
	assert_eq(before_choosing.phase, RunPhase.MAP)


func test_style_choice_is_refused_outside_a_card_event() -> void:
	var run: RunState = R.start()
	assert_ne(run.choose_event_style(CardStyle.POWER, R.reward_pool()), "")
	R.move_next(run)
	assert_ne(run.choose_event_style(CardStyle.POWER, R.reward_pool()), "")
	_win(run)
	assert_ne(run.choose_event_style(CardStyle.POWER, R.reward_pool()), "")


func test_a_reward_is_not_a_save_point_and_keeps_the_earlier_save() -> void:
	var run: RunState = _at_reward()

	assert_eq(RunSave.action_for(run), RunSaveAction.KEEP)
	assert_eq(RunSave.write(run), "")
	assert_push_error_count(1)


func test_acquired_cards_the_gold_and_the_next_id_survive_a_save_and_restore() -> void:
	var run: RunState = R.start(4)
	_fill_to_limit(run)
	var result: RunSaveLoad = RunSave.read(RunSave.write(run), R.save_content())

	assert_eq(result.status, RunSaveStatus.LOADED, result.problem)
	var restored: RunState = result.run
	assert_eq(restored.gold, run.gold)
	assert_true(run.gold > 0)
	assert_eq(restored.next_card_id, run.next_card_id)
	assert_eq(restored.reserve.map(func(c: RunCard) -> String: return "%d/%s/%s" % [c.id, c.card, c.is_upgraded]),
		run.reserve.map(func(c: RunCard) -> String: return "%d/%s/%s" % [c.id, c.card, c.is_upgraded]))
	assert_eq(restored.reserve.size(), 4)
	assert_eq(RunSave.write(restored), RunSave.write(run))


func test_after_a_restore_a_new_card_gets_the_next_unused_id() -> void:
	var run: RunState = R.start(4)
	R.move_next(run)
	_win(run)
	run.claim_reward(0)
	R.move_next(run)
	run.finish_battle_hp(30, 0)
	run.skip_reward()
	var restored: RunState = RunSave.read(RunSave.write(run), R.save_content()).run

	restored.move_to(restored.choices[0].id, R.encounters())
	if restored.phase == RunPhase.BATTLE:
		restored.finish_battle_hp(30, 0, R.reward_pool())
		restored.claim_reward(0)

	var ids: Array = (restored.deck + restored.reserve).map(func(c: RunCard) -> int: return c.id)
	var unique: Dictionary = {}
	for id in ids:
		unique[id] = true
	assert_eq(unique.size(), ids.size())
	assert_eq(restored.next_card_id, 8 if restored.phase == RunPhase.MAP and restored.reserve.size() == 2 else 7)


func test_the_same_choices_from_a_restored_save_give_the_same_offer() -> void:
	var run: RunState = R.start(8)
	R.move_next(run)
	var restored: RunState = RunSave.read(RunSave.write(run), R.save_content()).run

	_win(run)
	_win(restored)

	assert_eq(restored.reward_offer.cards, run.reward_offer.cards)
	assert_eq(restored.gold, run.gold)
