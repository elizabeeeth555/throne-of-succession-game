extends GutTest
## 編成（M4-DECK-001）：デッキと控えの位置交換（並べ替え・領域をまたぐ交換）、できない場面、戦闘の表示順、保存・復元。

const R = preload("res://test/unit/core/run/run_test_support.gd")


## 控えに2枚以上あるラン（マップを選ぶ段階）。通常戦に勝って、候補の先頭を獲得することを繰り返す。
func _run_with_reserve(count: int = 2) -> RunState:
	var run: RunState = R.start(3)
	while run.reserve.size() < count:
		if run.phase == RunPhase.MAP:
			R.move_next(run)
		if run.phase == RunPhase.BATTLE:
			assert_eq(run.finish_battle_hp(30, 0, R.reward_pool()), "")
			if run.reward_offer.cards.is_empty():
				run.skip_reward()
			else:
				assert_eq(run.claim_reward(0), "")
		elif run.phase == RunPhase.EVENT:
			R.clear(run)
	return run


func _ids(cards: Array[RunCard]) -> Array:
	return cards.map(func(c: RunCard) -> int: return c.id)


func _load(text: String) -> RunState:
	var result: RunSaveLoad = RunSave.read(text, R.save_content())
	assert_eq(result.status, RunSaveStatus.LOADED, result.problem)
	return result.run


func test_two_cards_in_the_deck_swap_places() -> void:
	var run: RunState = _run_with_reserve()
	var before: Array = _ids(run.deck)

	assert_eq(run.swap_cards(before[0], before[3]), "")

	assert_eq(_ids(run.deck), [before[3], before[1], before[2], before[0], before[4]])
	assert_eq(run.reserve.size(), 2)


func test_two_cards_in_the_reserve_swap_places() -> void:
	var run: RunState = _run_with_reserve()
	var deck: Array = _ids(run.deck)
	var reserve: Array = _ids(run.reserve)

	assert_eq(run.swap_cards(reserve[1], reserve[0]), "")

	assert_eq(_ids(run.reserve), [reserve[1], reserve[0]])
	assert_eq(_ids(run.deck), deck)


func test_a_deck_card_and_a_reserve_card_trade_places_across_the_areas() -> void:
	var run: RunState = _run_with_reserve()
	var deck: Array = _ids(run.deck)
	var reserve: Array = _ids(run.reserve)

	assert_eq(run.swap_cards(deck[2], reserve[1]), "")

	assert_eq(_ids(run.deck), [deck[0], deck[1], reserve[1], deck[3], deck[4]])
	assert_eq(_ids(run.reserve), [reserve[0], deck[2]])
	assert_eq(run.deck.size(), StarterKit.DECK_SIZE)
	assert_eq(run.card_count(), 7)


func test_the_order_of_the_arguments_does_not_matter_for_a_trade() -> void:
	var a: RunState = _run_with_reserve()
	var b: RunState = _run_with_reserve()
	var deck: Array = _ids(a.deck)
	var reserve: Array = _ids(a.reserve)

	a.swap_cards(deck[1], reserve[0])
	b.swap_cards(reserve[0], deck[1])

	assert_eq(_ids(a.deck), _ids(b.deck))
	assert_eq(_ids(a.reserve), _ids(b.reserve))


func test_a_card_keeps_its_id_and_upgrade_when_it_moves() -> void:
	var run: RunState = _run_with_reserve(1)
	var moved: RunCard = run.reserve[0]

	run.swap_cards(run.deck[0].id, moved.id)

	assert_eq(run.deck[0].id, moved.id)
	assert_eq(run.deck[0].card, moved.card)
	assert_eq(run.deck[0].is_upgraded, moved.is_upgraded)


func test_the_owned_cards_and_the_same_name_total_do_not_change() -> void:
	var run: RunState = _run_with_reserve(3)
	var names_before: Array = (run.deck + run.reserve).map(func(c: RunCard) -> String: return c.card)
	names_before.sort()

	run.swap_cards(run.deck[0].id, run.reserve[2].id)
	run.swap_cards(run.deck[4].id, run.reserve[0].id)

	var names_after: Array = (run.deck + run.reserve).map(func(c: RunCard) -> String: return c.card)
	names_after.sort()
	assert_eq(names_after, names_before)
	for card_name: String in names_after:
		assert_lte(names_after.count(card_name), RewardRules.MAX_SAME_NAME)


func test_the_same_card_twice_changes_nothing() -> void:
	var run: RunState = _run_with_reserve()
	var deck: Array = _ids(run.deck)

	assert_ne(run.swap_cards(deck[0], deck[0]), "")

	assert_eq(_ids(run.deck), deck)


func test_a_card_that_is_not_owned_changes_nothing() -> void:
	var run: RunState = _run_with_reserve()
	var deck: Array = _ids(run.deck)

	assert_ne(run.swap_cards(deck[0], 999), "")
	assert_ne(run.swap_cards(999, deck[0]), "")

	assert_eq(_ids(run.deck), deck)


func test_it_cannot_be_done_in_battle_events_or_rewards() -> void:
	var run: RunState = _run_with_reserve()
	var deck: Array = _ids(run.deck)
	var reserve: Array = _ids(run.reserve)

	R.move_next(run)
	while run.phase == RunPhase.EVENT:
		assert_ne(run.swap_cards(deck[0], reserve[0]), "", "イベント中")
		R.clear(run)
		R.move_next(run)
	assert_eq(run.phase, RunPhase.BATTLE)
	assert_ne(run.swap_cards(deck[0], reserve[0]), "", "戦闘中")

	run.finish_battle_hp(30, 0, R.reward_pool())
	assert_eq(run.phase, RunPhase.REWARD)
	assert_ne(run.swap_cards(deck[0], reserve[0]), "", "報酬中")

	assert_eq(_ids(run.deck), deck)
	assert_eq(_ids(run.reserve), reserve)


func test_it_cannot_be_done_after_the_run_ends() -> void:
	var run: RunState = _run_with_reserve()
	run.retire()

	assert_ne(run.swap_cards(run.deck[0].id, run.reserve[0].id), "")


func test_the_battle_hand_follows_the_deck_order_after_swaps() -> void:
	var run: RunState = _run_with_reserve()
	run.swap_cards(run.deck[0].id, run.deck[4].id)
	run.swap_cards(run.deck[2].id, run.reserve[0].id)
	var expected: Array = _ids(run.deck)
	var expected_cards: Array = run.deck.map(func(c: RunCard) -> String: return c.card)

	while run.phase != RunPhase.BATTLE:
		R.move_next(run)
		if run.phase == RunPhase.EVENT:
			R.clear(run)
	var setup: CombatantSetup = run.create_hero_setup(R.resolve_card)

	assert_eq(setup.playables.map(func(p: CardInstance) -> int: return p.id), expected)
	assert_eq(setup.playables.map(func(p: CardInstance) -> String: return p.definition.id), expected_cards)


func test_the_deck_order_and_the_reserve_survive_a_save_and_restore() -> void:
	var run: RunState = _run_with_reserve(3)
	run.swap_cards(run.deck[0].id, run.deck[3].id)
	run.swap_cards(run.deck[1].id, run.reserve[2].id)
	run.swap_cards(run.reserve[0].id, run.reserve[1].id)

	var restored: RunState = _load(RunSave.write(run))

	assert_eq(restored.deck.map(func(c: RunCard) -> String: return "%d/%s/%s" % [c.id, c.card, c.is_upgraded]), run.deck.map(func(c: RunCard) -> String: return "%d/%s/%s" % [c.id, c.card, c.is_upgraded]))
	assert_eq(restored.reserve.map(func(c: RunCard) -> String: return "%d/%s/%s" % [c.id, c.card, c.is_upgraded]), run.reserve.map(func(c: RunCard) -> String: return "%d/%s/%s" % [c.id, c.card, c.is_upgraded]))
	assert_eq(restored.next_card_id, run.next_card_id)
	assert_eq(RunSave.write(restored), RunSave.write(run))


func test_a_swap_after_a_restore_works_and_saves_again() -> void:
	var run: RunState = _run_with_reserve(2)
	var restored: RunState = _load(RunSave.write(run))

	assert_eq(restored.swap_cards(restored.deck[0].id, restored.reserve[1].id), "")
	var again: RunState = _load(RunSave.write(restored))

	assert_eq(_ids(again.deck), _ids(restored.deck))
	assert_eq(_ids(again.reserve), _ids(restored.reserve))
	assert_eq(again.deck[0].id, run.reserve[1].id)
