extends GutTest
## 循環制の手札以外のカードの置き場（M4-SIM-002）：入替・整列・底送り・再演・サーチの移動と、転位・トップから外れたの判定。

func _card(id: int) -> CardInstance:
	var definition := CardDefinition.create("test_col_%d" % id, "カード%d" % id, CardKind.ATTACK, CardStyle.COMMON, [] as Array[int], CardEffect.new())
	return CardInstance.new(id, definition, false)


func _column(count: int) -> CardColumn:
	var deck: Array[Playable] = []
	for i in count:
		deck.append(_card(i + 1))
	return CardColumn.create(deck)


func _keys(cards: Array) -> Array:
	return cards.map(func(c: Playable) -> Variant: return c.key)


func _use(column: CardColumn, key: int) -> void:
	column.note_used(column.take_from_deck([key])[0], false)


func test_swap_ends_exchanges_the_top_and_bottom_and_reports_both_as_moved_and_the_old_top_as_left() -> void:
	var column := _column(4)

	var move := column.swap_ends()

	assert_eq(_keys(column.deck_cards()), [4, 2, 3, 1])
	assert_eq(_keys(move["moved"]), [1, 4])
	assert_eq(_keys(move["returned"]), [])
	assert_eq(move["left_top"].key, 1)
	assert_eq(column.shifted_count(), 2)


func test_swap_ends_with_fewer_than_two_cards_moves_nothing() -> void:
	var column := _column(1)
	var move := column.swap_ends()
	assert_eq(move["moved"].size(), 0)
	assert_null(move["left_top"])
	assert_eq(column.shifted_count(), 0)


func test_reorder_top_reports_only_the_cards_whose_position_changed() -> void:
	var column := _column(5)

	var move := column.reorder_top(3, [3, 2, 1])

	assert_eq(_keys(column.deck_cards()), [3, 2, 1, 4, 5])
	assert_eq(_keys(move["moved"]), [3, 1], "2は真ん中のまま")
	assert_eq(move["left_top"].key, 1)


func test_reorder_top_keeping_the_top_does_not_report_a_left_top() -> void:
	var column := _column(5)
	var move := column.reorder_top(3, [1, 3, 2])
	assert_eq(_keys(move["moved"]), [3, 2])
	assert_null(move["left_top"])


func test_reorder_top_rejects_a_wrong_set_of_keys_and_changes_nothing() -> void:
	var column := _column(4)
	column.reorder_top(2, [1, 3])
	column.reorder_top(2, [1, 1])
	column.reorder_top(2, [1])
	assert_push_error_count(3)
	assert_eq(_keys(column.deck_cards()), [1, 2, 3, 4])
	assert_eq(column.shifted_count(), 0)


func test_reorder_top_uses_all_cards_when_the_deck_is_shorter() -> void:
	var column := _column(2)
	var move := column.reorder_top(3, [2, 1])
	assert_eq(_keys(move["moved"]), [2, 1])


func test_send_to_bottom_moves_a_used_card_into_the_deck_and_reports_it_as_returned() -> void:
	var column := _column(4)
	_use(column, 1)
	_use(column, 2)
	assert_eq(_keys(column.used_cards()), [1, 2])

	var move := column.send_to_bottom(1)

	assert_eq(_keys(column.deck_cards()), [3, 4, 1])
	assert_eq(_keys(column.used_cards()), [2])
	assert_eq(_keys(move["moved"]), [1])
	assert_eq(_keys(move["returned"]), [1])
	assert_null(move["left_top"])


func test_send_to_bottom_into_an_empty_deck_makes_it_the_top_without_a_left_top() -> void:
	var column := _column(1)
	_use(column, 1)
	var move := column.send_to_bottom(1)
	assert_eq(_keys(column.deck_cards()), [1])
	assert_null(move["left_top"])


func test_send_to_bottom_of_a_card_that_is_not_used_is_an_error() -> void:
	var column := _column(3)
	column.send_to_bottom(2)
	assert_push_error_count(1)
	assert_eq(column.shifted_count(), 0)


func test_replay_puts_the_used_cards_on_top_in_reverse_order_and_pushes_the_old_top_down() -> void:
	var column := _column(5)
	_use(column, 1)
	_use(column, 2)
	_use(column, 3)

	var move := column.replay()

	assert_eq(_keys(column.deck_cards()), [3, 2, 1, 4, 5])
	assert_eq(_keys(move["moved"]), [3, 2, 1])
	assert_eq(_keys(move["returned"]), [3, 2, 1])
	assert_eq(move["left_top"].key, 4)
	assert_eq(column.used_cards().size(), 0)


func test_replay_without_used_cards_does_nothing() -> void:
	var column := _column(3)
	var move := column.replay()
	assert_eq(move["moved"].size(), 0)
	assert_eq(_keys(column.deck_cards()), [1, 2, 3])


func test_take_from_deck_removes_the_cards_without_counting_a_shift() -> void:
	var column := _column(5)
	var taken := column.take_from_deck([4, 2])
	assert_eq(_keys(taken), [4, 2])
	assert_eq(_keys(column.deck_cards()), [1, 3, 5])
	assert_eq(column.shifted_count(), 0)


func test_end_turn_returns_used_cards_to_the_bottom_without_counting_shifts_and_clears_the_turn_records() -> void:
	var column := _column(4)
	_use(column, 1)
	column.swap_ends()
	column.mark_free(3)
	assert_gt(column.shifted_count(), 0)

	column.end_turn()

	# 入替の前に1が使用済みなので、デッキは [2,3,4] → 入替で [4,3,2]、使用済みの1が後ろへ。
	assert_eq(_keys(column.deck_cards()), [4, 3, 2, 1])
	assert_eq(column.used_cards().size(), 0)
	assert_eq(column.shifted_count(), 0)
	assert_false(column.is_free(3))


func test_used_colors_collects_the_counted_colors_of_the_used_cards_only() -> void:
	var column := _column(4)
	column.set_payment(1, [ManaColor.RED, ManaColor.RED] as Array[int], false)
	column.set_payment(2, [ManaColor.YELLOW] as Array[int], false)
	column.set_payment(3, [ManaColor.BLUE] as Array[int], false)
	_use(column, 1)
	_use(column, 2)

	assert_eq(column.used_colors(), [ManaColor.RED, ManaColor.YELLOW])

	column.send_to_bottom(2)
	assert_eq(column.used_colors(), [ManaColor.RED], "デッキへ戻ったカードは数えない")


func test_copy_is_independent() -> void:
	var column := _column(3)
	var copy := column.copy()
	column.swap_ends()
	assert_eq(_keys(copy.deck_cards()), [1, 2, 3])
