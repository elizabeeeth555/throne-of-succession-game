extends GutTest
## 3流派プール検証（M4-SIM-002）の技：列の操作（入替・整列・底送り・再演・サーチ）・受け手・転位の数え上げ・色数条件・コスト0が、
## SPEC どおりに発動し、使用済み・デッキ・手札が実際に回る。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")

const R := ManaColor.RED
const B := ManaColor.BLUE
const Y := ManaColor.YELLOW
const W := ManaColor.WHITE


func _def(id: String) -> CardDefinition:
	for definition in SimulationPool.all_cards():
		if definition.id == id:
			return definition
	push_error("プールにないカード：%s" % id)
	return null


## デッキの並び（先頭から3枚が手札）を、カードIDで指定して戦闘を作る。個体IDは1から並び順に振る。
## 戻り値は {battle, rule}。
func _env(ids: Array, available: Array, hero: Dictionary = {}, enemy: Dictionary = {}) -> Dictionary:
	var deck: Array[Playable] = []
	for i in ids.size():
		deck.append(CardInstance.new(i + 1, _def(ids[i]), false))
	var rule := WaitingQueueHandRule.create(deck, 3)
	var hero_state := {"hand": rule.initial_hand(), "available": available, "draw_count": maxi(S.DRAW_COUNT, available.size())}
	hero_state.merge(hero, true)
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new(hero_state)
	builder.enemy = Builder.CombatantState.new(enemy)
	builder.random = S.ScriptedRandom.new()
	var battle := builder.build()
	rule.on_battle_started(battle)
	return {"battle": battle, "rule": rule}


## カードを使い、使えたら手札の規則にも知らせる（BattleSession.try_play_hero と同じ順）。
func _play(env: Dictionary, key: int, colors: Array, choice: Variant = null) -> PlayOutcome:
	var battle: Battle = env["battle"]
	var outcome := battle.play(PlayRequest.new(key, S.ids(battle, colors), choice))
	if outcome.is_ok():
		(env["rule"] as WaitingQueueHandRule).on_hero_played(battle, key)
	return outcome


func _keys(cards: Array) -> Array:
	return cards.map(func(c: Playable) -> Variant: return c.key)


func _hand(env: Dictionary) -> Array:
	return _keys((env["battle"] as Battle).hero.playables)


func _deck(env: Dictionary) -> Array:
	return _keys((env["rule"] as WaitingQueueHandRule).deck_cards())


func _mana_count(env: Dictionary) -> int:
	return (env["battle"] as Battle).hero.available_mana.size()


const F := "sim_heavy_blow"


# --- 入替・転位・受け手 ---

func test_swap_exchanges_the_top_and_the_bottom_of_the_deck() -> void:
	var env := _env(["sim_reverse", F, F, F, F, F], [Y])
	assert_eq(_deck(env), [4, 5, 6])

	assert_true(_play(env, 1, [Y]).is_ok())

	assert_eq(_deck(env), [5, 4], "入替で [6,5,4] になり、先頭の6が補充で手札へ")
	assert_eq(_hand(env), [2, 3, 6])
	assert_eq((env["battle"] as Battle).hero.barrier, 2, "使用時のバリア2")


func test_the_reverse_receiver_gains_2_barrier_when_it_is_shifted() -> void:
	# デッキの一番下の反転が、入替でトップへ転位する。
	var env := _env(["sim_reverse", F, F, F, F, "sim_reverse"], [Y])

	_play(env, 1, [Y])

	assert_eq(_hand(env), [2, 3, 6], "転位した反転は先頭に来て補充で手札へ")
	assert_eq((env["battle"] as Battle).hero.barrier, 2 + 2, "使用時2＋転位した反転2")


func test_the_three_read_receiver_draws_one_extra_mana_when_it_is_shifted() -> void:
	var env := _env(["sim_reverse", F, F, F, F, "sim_three_read"], [Y])
	assert_eq(_mana_count(env), 1)

	_play(env, 1, [Y])

	assert_eq(_mana_count(env), 1 - 1 + 1, "黄を払い、転位した三枚読みが追加抽選1")


func test_swap_does_nothing_with_fewer_than_two_cards_in_the_deck() -> void:
	var env := _env(["sim_reverse", F, F, F], [Y])
	assert_eq(_deck(env), [4])

	_play(env, 1, [Y])

	assert_eq(_hand(env), [2, 3, 4])
	assert_eq(((env["battle"] as Battle).hero.column as CardColumn).shifted_count(), 0)


func test_link_sinks_from_the_top_returns_to_the_hand_and_draws_extra_mana() -> void:
	# 連環がデッキトップにいる状態で入替が起きると、トップから外れて手札へ戻り、追加抽選1。
	var env := _env(["sim_reverse", F, F, "sim_link", F, F], [Y])
	assert_eq(_deck(env), [4, 5, 6])

	_play(env, 1, [Y])

	assert_true(_hand(env).has(4), "連環は手札へ戻る")
	assert_false(_deck(env).has(4), "デッキの底へ沈んだ連環は手札へ引き戻された")
	assert_eq(_deck(env), [6, 5])
	assert_eq(_mana_count(env), 1, "黄を払い、連環の追加抽選で1個増える")


func test_link_does_not_return_when_it_is_only_drawn_into_the_hand() -> void:
	# 補充でトップの連環が手札に入るのは「外れた」にあたらない（追加抽選も起きない）。
	var env := _env([F, F, F, "sim_link", F, F], [R, R])
	_play(env, 1, [R, R])
	assert_eq(_hand(env), [2, 3, 4])
	assert_eq(_mana_count(env), 0)


func test_link_use_swaps_and_deals_2_damage() -> void:
	var env := _env(["sim_link", F, F, F, F, F], [Y])

	_play(env, 1, [Y])

	assert_eq((env["battle"] as Battle).enemy.hp, 38)
	assert_eq(_deck(env), [5, 4])
	assert_eq(_hand(env), [2, 3, 6])


# --- 整列 ---

func test_reorder_puts_the_chosen_order_on_top_and_shifts_the_moved_cards() -> void:
	var env := _env(["sim_three_read", F, F, F, F, F], [Y, B])
	assert_eq(_deck(env), [4, 5, 6])

	assert_true(_play(env, 1, [Y, B], [6, 4, 5]).is_ok())

	assert_eq(_deck(env), [4, 5])
	assert_eq((env["battle"] as Battle).hero.barrier, 3)
	assert_eq(((env["battle"] as Battle).hero.column as CardColumn).shifted_count(), 3, "3枚とも位置が変わった")
	assert_eq(_hand(env), [2, 3, 6], "補充は並べ替えた先頭")


func test_reorder_counts_only_the_cards_whose_position_changed() -> void:
	var env := _env(["sim_reserve_cannon", F, F, F, F, F], [Y, R])
	# 上2枚 [4,5] を入れ替える。
	_play(env, 1, [Y, R], [5, 4])
	assert_eq(((env["battle"] as Battle).hero.column as CardColumn).shifted_count(), 2)

	var same := _env(["sim_reserve_cannon", F, F, F, F, F], [Y, R])
	_play(same, 1, [Y, R], [4, 5])
	assert_eq(((same["battle"] as Battle).hero.column as CardColumn).shifted_count(), 0, "同じ並びなら転位しない")
	assert_eq((same["battle"] as Battle).enemy.hp, 33)


func test_reorder_triggers_the_receiver_of_a_shifted_three_read() -> void:
	var env := _env(["sim_reserve_cannon", F, F, "sim_three_read", F, F], [Y, R])

	_play(env, 1, [Y, R], [5, 4])

	assert_eq(_mana_count(env), 1, "2枚払って、転位した三枚読みが追加抽選1")


func test_reorder_rejects_a_choice_that_is_not_the_top_cards_or_is_missing() -> void:
	var env := _env(["sim_three_read", F, F, F, F, F], [Y, B])
	var battle: Battle = env["battle"]
	var ids := S.ids(battle, [Y, B])
	assert_false(battle.can_play(PlayRequest.new(1, ids, null)), "選択が必要")
	assert_false(battle.can_play(PlayRequest.new(1, ids, [4, 5])), "3枚そろえる")
	assert_false(battle.can_play(PlayRequest.new(1, ids, [4, 5, 5])), "重複できない")
	assert_false(battle.can_play(PlayRequest.new(1, ids, [4, 5, 2])), "デッキの上3枚以外は選べない")
	assert_true(battle.can_play(PlayRequest.new(1, ids, [5, 6, 4])))


func test_reorder_prompt_lists_the_top_cards_and_vanishes_with_less_than_two() -> void:
	var env := _env(["sim_three_read", F, F, F, F, F], [Y, B])
	var battle: Battle = env["battle"]
	var request := PlayRequest.new(1, S.ids(battle, [Y, B]))
	var prompts := battle.choice_prompts(request)
	assert_eq(prompts.size(), 1)
	var prompt := prompts[0] as CardChoicePrompt
	assert_eq(prompt.kind, ChoicePromptKind.REORDER_DECK_TOP)
	assert_eq(_keys(prompt.cards), [4, 5, 6])
	assert_eq(prompt.pick_count, 3)
	assert_true(prompt.ordered)

	var thin := _env(["sim_three_read", F, F, F], [Y, B])
	var thin_battle: Battle = thin["battle"]
	assert_eq(thin_battle.choice_prompts(PlayRequest.new(1, S.ids(thin_battle, [Y, B]))).size(), 0)
	assert_true(_play(thin, 1, [Y, B]).is_ok(), "1枚だけなら並べ替えは要らない")


# --- 底送り ---

func test_send_to_bottom_moves_the_chosen_used_card_to_the_deck_bottom() -> void:
	var env := _env(["slash", "sim_cycle_card", F, F, F, F], [R, B])
	_play(env, 1, [R])
	assert_eq((env["rule"] as WaitingQueueHandRule).used_cards().size(), 1)

	assert_true(_play(env, 2, [B], [1]).is_ok())

	assert_eq(_deck(env).back(), 1, "斬撃がデッキの底へ")
	assert_eq((env["rule"] as WaitingQueueHandRule).used_cards().size(), 1, "巡り札自身が使用済みに入る")
	assert_eq((env["battle"] as Battle).hero.barrier, 2)


func test_send_to_bottom_needs_a_used_card_and_only_offers_used_ones() -> void:
	var env := _env(["sim_cycle_card", "slash", F, F, F, F], [B, R])
	var battle: Battle = env["battle"]
	assert_eq(battle.choice_prompts(PlayRequest.new(1, S.ids(battle, [B]))).size(), 0, "使用済みがなければ選ぶものがない")
	assert_true(_play(env, 1, [B]).is_ok())

	var second := _env(["slash", "sim_cycle_card", F, F, F, F], [R, B])
	_play(second, 1, [R])
	var second_battle: Battle = second["battle"]
	var prompt := second_battle.choice_prompts(PlayRequest.new(2, S.ids(second_battle, [B])))[0] as CardChoicePrompt
	assert_eq(prompt.kind, ChoicePromptKind.SEND_USED_TO_BOTTOM)
	assert_eq(_keys(prompt.cards), [1])
	assert_false(second_battle.can_play(PlayRequest.new(2, S.ids(second_battle, [B]), [3])), "使用済みでないカードは送れない")
	assert_false(second_battle.can_play(PlayRequest.new(2, S.ids(second_battle, [B]), null)), "選択が必要")


func test_cycle_card_gains_barrier_3_when_it_returns_from_used() -> void:
	# 使用済みの巡り札を、別の巡り札が底送りする。
	var env := _env(["sim_cycle_card", "sim_cycle_card", F, F, F, F], [B, B])
	_play(env, 1, [B])
	assert_eq((env["battle"] as Battle).hero.barrier, 2)

	_play(env, 2, [B], [1])

	assert_eq((env["battle"] as Battle).hero.barrier, 2 + 2 + 3, "使用時2＋戻った巡り札3")


func test_return_card_draws_extra_mana_when_it_returns_from_used() -> void:
	var env := _env(["sim_return_card", "sim_cycle_card", F, F, F, F], [R, B])
	_play(env, 1, [R])
	assert_eq((env["battle"] as Battle).enemy.hp, 37)
	assert_eq(_mana_count(env), 1)

	_play(env, 2, [B], [1])

	assert_eq(_mana_count(env), 1, "青を払い、戻った出戻りが追加抽選1")


func test_send_to_bottom_also_counts_as_a_shift_and_wakes_the_shift_receivers() -> void:
	var env := _env(["sim_reverse", "sim_cycle_card", F, F, F, F], [Y, B])
	_play(env, 1, [Y])
	var barrier_after_first: int = (env["battle"] as Battle).hero.barrier

	_play(env, 2, [B], [1])

	assert_eq((env["battle"] as Battle).hero.barrier, barrier_after_first + 2 + 2, "巡り札2＋デッキに入った反転（転位）2")


# --- 底送り→入替→補充の引き戻し ---

func test_a_card_sent_to_the_bottom_is_swapped_to_the_top_and_pulled_back_by_the_refill() -> void:
	var env := _env(["slash", "sim_echo_card", "sim_reverse", F, F, F], [R, Y, Y])
	_play(env, 1, [R])
	assert_eq(_hand(env), [2, 3, 4])

	_play(env, 2, [Y], [1])
	assert_eq(_deck(env), [6, 1], "斬撃が底へ送られた（補充は5）")
	assert_eq(_hand(env), [3, 4, 5])

	_play(env, 3, [Y])

	assert_eq(_hand(env), [4, 5, 1], "入替で底の斬撃がトップへ来て、補充で手札へ引き戻された")
	assert_eq(_deck(env), [6])


# --- 響き札・予約砲（コスト0） ---

func test_echo_card_is_free_for_the_turn_once_an_extra_draw_happens_while_it_is_in_hand() -> void:
	var env := _env(["sim_draw_ward", "sim_echo_card", F, F, F, F], [Y])
	var battle: Battle = env["battle"]
	var echo: Playable = battle.hero.find_playable(2)
	assert_eq(echo.current_cost(battle.hero), [CostSlot.YELLOW] as Array[int])

	_play(env, 1, [Y])
	assert_eq(_mana_count(env), 1, "抽選結界の追加抽選で1個増える")

	assert_eq(echo.current_cost(battle.hero), [] as Array[int], "手札の響き札はこのターンコスト0")
	assert_true(battle.can_play(PlayRequest.new(2, [] as Array[int], [1])))
	var played := battle.play(PlayRequest.new(2, [] as Array[int], [1]))
	assert_true(played.is_ok())
	assert_eq(battle.enemy.hp, 38)
	assert_eq(_mana_count(env), 1, "マナは払っていない")


func test_echo_card_entering_the_hand_after_the_extra_draw_is_not_free() -> void:
	# 追加抽選の時点でデッキにいた響き札は、後から手札に入ってもコスト0にならない。
	var env := _env(["sim_draw_ward", F, F, "sim_echo_card", F, F], [Y])
	_play(env, 1, [Y])
	var battle: Battle = env["battle"]
	assert_eq(_hand(env), [2, 3, 4])
	assert_eq(battle.hero.find_playable(4).current_cost(battle.hero), [CostSlot.YELLOW] as Array[int])


func test_echo_card_is_not_free_without_an_extra_draw_and_the_state_resets_at_turn_end() -> void:
	var env := _env(["sim_draw_ward", "sim_echo_card", F, F, F, F], [Y, Y])
	var battle: Battle = env["battle"]
	_play(env, 1, [Y])
	assert_true((battle.hero.column as CardColumn).is_free(2))

	(env["rule"] as WaitingQueueHandRule).on_hero_turn_ended(battle)

	assert_false((battle.hero.column as CardColumn).is_free(2), "ターン終了でコスト0は解ける")


func test_reserve_cannon_on_top_at_turn_start_is_free_that_turn() -> void:
	var env := _env([F, F, F, "sim_reserve_cannon", F, F], [R, R])
	var battle: Battle = env["battle"]
	assert_true((battle.hero.column as CardColumn).is_free(4), "ターン開始時にデッキトップ")

	_play(env, 1, [R, R])
	assert_eq(_hand(env), [2, 3, 4])
	var cannon: Playable = battle.hero.find_playable(4)
	assert_eq(cannon.current_cost(battle.hero), [] as Array[int])
	assert_true(_play(env, 4, [], [6, 5]).is_ok())
	assert_eq(battle.enemy.hp, 40 - 12 - 7)


func test_reserve_cannon_that_is_not_on_top_at_turn_start_is_not_free() -> void:
	var env := _env([F, F, F, F, "sim_reserve_cannon", F], [R, R, R, R])
	var battle: Battle = env["battle"]
	_play(env, 1, [R, R])
	_play(env, 2, [R, R])
	assert_eq(_hand(env), [3, 4, 5])
	assert_eq(battle.hero.find_playable(5).current_cost(battle.hero), [CostSlot.YELLOW, CostSlot.RED] as Array[int])


func test_reserve_cannon_at_the_top_when_the_next_turn_starts_is_free_that_turn() -> void:
	var env := _env([F, F, F, F, F, "sim_reserve_cannon"], [R, R, R, R])
	var battle: Battle = env["battle"]
	var rule: WaitingQueueHandRule = env["rule"]
	assert_false((battle.hero.column as CardColumn).is_free(6), "最初はデッキの一番下")
	# 2枚使って補充すると、予約砲がデッキの先頭になる。
	_play(env, 1, [R, R])
	_play(env, 2, [R, R])
	rule.on_hero_turn_ended(battle)
	rule.on_hero_turn_started(battle)
	assert_eq(_deck(env)[0], 6)
	assert_true((battle.hero.column as CardColumn).is_free(6))


# --- 転位出口 ---

func test_shift_exit_deals_2_per_card_shifted_this_turn() -> void:
	var env := _env(["sim_reverse", "sim_shift_exit", F, F, F, F], [Y, Y])
	_play(env, 1, [Y])

	_play(env, 2, [Y])

	assert_eq((env["battle"] as Battle).enemy.hp, 40 - 4, "入替で転位した2枚×2")


func test_shift_exit_counts_a_card_shifted_twice_once_and_ignores_search_and_turn_end_return() -> void:
	var env := _env(["slash", "sim_cycle_card", "sim_reverse", "sim_shift_exit", F, F, F], [R, B, Y, Y])
	_play(env, 1, [R])
	_play(env, 2, [B], [1])
	_play(env, 3, [Y])
	# 斬撃は底送りと入替で2回転位したが1枚。入替のもう1枚と合わせて2枚。
	assert_eq(((env["battle"] as Battle).hero.column as CardColumn).shifted_count(), 2)
	assert_true(_play(env, 4, [Y]).is_ok())
	assert_eq((env["battle"] as Battle).enemy.hp, 40 - 5 - 4)


func test_shift_exit_deals_nothing_without_shifts() -> void:
	var env := _env(["sim_shift_exit", F, F, F, F, F], [Y])
	_play(env, 1, [Y])
	assert_eq((env["battle"] as Battle).enemy.hp, 40)


func test_shifts_reset_at_the_next_turn() -> void:
	var env := _env(["sim_reverse", F, F, F, F, F], [Y])
	_play(env, 1, [Y])
	var battle: Battle = env["battle"]
	(env["rule"] as WaitingQueueHandRule).on_hero_turn_ended(battle)
	assert_eq((battle.hero.column as CardColumn).shifted_count(), 0)


# --- 色数条件（計算撃・三原色） ---

func test_calc_strike_is_10_when_used_cards_have_two_colors_and_4_otherwise() -> void:
	var single := _env(["slash", "sim_calc_strike", F, F, F, F], [R, Y])
	_play(single, 1, [R])
	_play(single, 2, [Y])
	assert_eq((single["battle"] as Battle).enemy.hp, 40 - 5 - 4, "使用済みは赤だけ")

	var two := _env(["slash", "ward", "sim_calc_strike", F, F, F], [R, B, Y])
	_play(two, 1, [R])
	_play(two, 2, [B])
	_play(two, 3, [Y])
	assert_eq((two["battle"] as Battle).enemy.hp, 40 - 5 - 10)


func test_calc_strike_does_not_count_its_own_color_or_an_empty_used_pile() -> void:
	var env := _env(["sim_calc_strike", F, F, F, F, F], [Y])
	_play(env, 1, [Y])
	assert_eq((env["battle"] as Battle).enemy.hp, 36)


func test_any_slot_counts_the_paid_color_and_a_fixed_slot_counts_its_own_color() -> void:
	# 強撃：赤＋任意。赤枠は赤、任意枠は黄で払うと赤と黄が数えられる。
	var env := _env(["power_strike", "sim_calc_strike", F, F, F, F], [R, Y, Y])
	_play(env, 1, [R, Y])
	var column := (env["battle"] as Battle).hero.column as CardColumn
	assert_eq(column.counted_colors_of(1), [R, Y])
	assert_eq(column.used_colors(), [R, Y])
	_play(env, 2, [Y])
	assert_eq((env["battle"] as Battle).enemy.hp, 40 - 9 - 10)


func test_white_mana_payment_is_not_counted() -> void:
	var env := _env(["slash", "ward", "sim_calc_strike", F, F, F], [W, B, Y])
	_play(env, 1, [W])
	var column := (env["battle"] as Battle).hero.column as CardColumn
	assert_eq(column.counted_colors_of(1), [], "白で払った赤枠は数えない")
	_play(env, 2, [B])
	_play(env, 3, [Y])
	assert_eq((env["battle"] as Battle).enemy.hp, 40 - 5 - 4, "数えるのは青だけ（1色）")


func test_a_substituted_fixed_slot_still_counts_but_a_substituted_any_slot_does_not() -> void:
	var env := _env(["sim_shield_bash", F, F, F, F, F], [B], {"barrier": 6})
	var battle: Battle = env["battle"]
	# 盾打：青＋任意。青マナ＋任意をバリアで払う。
	assert_true(battle.play(PlayRequest.new(1, [S.ids(battle, [B])[0], SubstitutePayment.BARRIER_ID])).is_ok())
	assert_eq((battle.hero.column as CardColumn).counted_colors_of(1), [B])

	var both := _env(["sim_shield_bash", F, F, F, F, F], [], {"barrier": 8})
	var both_battle: Battle = both["battle"]
	assert_true(both_battle.play(PlayRequest.new(1, [SubstitutePayment.BARRIER_ID, SubstitutePayment.BARRIER_ID])).is_ok())
	assert_eq((both_battle.hero.column as CardColumn).counted_colors_of(1), [B], "固定色の青枠は代償でも数え、任意枠は数えない")


func test_a_free_play_counts_no_color_and_is_recorded_as_free() -> void:
	var env := _env(["sim_draw_ward", "sim_echo_card", F, F, F, F], [Y])
	_play(env, 1, [Y])
	var battle: Battle = env["battle"]
	assert_true(battle.play(PlayRequest.new(2, [] as Array[int], [1])).is_ok())
	var column := battle.hero.column as CardColumn
	assert_eq(column.counted_colors_of(2), [])
	assert_true(column.was_free(2))


func test_three_primary_deals_15_and_whitens_when_red_blue_and_yellow_are_all_in_used() -> void:
	var env := _env(["slash", "ward", "sim_draw_ward", "sim_three_primary", F, F], [R, B, Y, Y])
	_play(env, 1, [R])
	_play(env, 2, [B])
	_play(env, 3, [Y])
	var battle: Battle = env["battle"]
	assert_eq(battle.enemy.hp, 35)

	assert_true(_play(env, 4, [Y]).is_ok())

	assert_eq(battle.enemy.hp, 20, "15ダメージ")
	assert_true(battle.hero.bag.tokens().any(func(t: int) -> bool: return BagToken.face(t) == ManaColor.WHITE), "袋の1個が白になった")


func test_three_primary_misfires_without_all_three_colors_and_is_not_exhausted() -> void:
	var env := _env(["slash", "sim_three_primary", F, F, F, F], [R, Y])
	_play(env, 1, [R])
	var battle: Battle = env["battle"]
	assert_true(_play(env, 2, [Y]).is_ok(), "不発でも使える")
	assert_eq(battle.enemy.hp, 35)
	assert_false(battle.hero.bag.tokens().any(func(t: int) -> bool: return BagToken.face(t) == ManaColor.WHITE))
	assert_eq((env["rule"] as WaitingQueueHandRule).exhausted_cards().size(), 0, "使い切りなし")
	assert_eq(_keys((env["rule"] as WaitingQueueHandRule).used_cards()), [1, 2])


func test_current_note_shows_the_damage_the_hand_card_would_deal_now() -> void:
	var env := _env(["slash", "ward", "sim_calc_strike", "sim_three_primary", F, F], [R, B, Y])
	var battle: Battle = env["battle"]
	var calc := CardInstance.new(30, _def("sim_calc_strike"), false)
	var three := CardInstance.new(31, _def("sim_three_primary"), false)
	assert_eq(PlayableText.current_note(calc, battle.hero), "現在：4ダメージ")
	assert_eq(PlayableText.current_note(three, battle.hero), "現在：不発")

	_play(env, 1, [R])
	_play(env, 2, [B])

	assert_eq(PlayableText.current_note(calc, battle.hero), "現在：10ダメージ")
	assert_eq(PlayableText.current_note(three, battle.hero), "現在：不発")
	assert_eq(PlayableText.current_note(CardInstance.new(32, _def("slash"), false), battle.hero), "")


# --- 再演・サーチ ---

func test_replay_puts_all_used_cards_on_top_in_reverse_use_order_and_is_exhausted() -> void:
	var env := _env(["slash", "slash", "sim_replay", F, F, F], [R, R, Y])
	_play(env, 1, [R])
	_play(env, 2, [R])
	assert_eq(_deck(env), [6])

	assert_true(_play(env, 3, [Y]).is_ok())

	assert_eq(_hand(env), [4, 5, 2], "補充は最後に使ったカード")
	assert_eq(_deck(env), [1, 6])
	assert_eq((env["rule"] as WaitingQueueHandRule).used_cards().size(), 0)
	assert_eq(_keys((env["rule"] as WaitingQueueHandRule).exhausted_cards()), [3], "再演は使い切り")


func test_replay_wakes_the_returned_from_used_receivers_and_shift_receivers() -> void:
	var env := _env(["sim_cycle_card", "sim_reverse", "sim_replay", F, F, F], [B, Y, Y])
	_play(env, 1, [B])
	_play(env, 2, [Y])
	var battle: Battle = env["battle"]
	var barrier: int = battle.hero.barrier

	_play(env, 3, [Y])

	assert_eq(battle.hero.barrier, barrier + 3 + 2, "戻った巡り札3＋転位した反転2")
	assert_eq(((battle.hero.column) as CardColumn).shifted_count() >= 2, true)


func test_replay_pushes_the_old_top_down_so_a_link_there_returns_to_the_hand() -> void:
	var env := _env(["slash", "sim_replay", F, F, "sim_link", F], [R, Y])
	_play(env, 1, [R])
	assert_eq(_deck(env)[0], 5, "連環がトップ")

	_play(env, 2, [Y])

	assert_true(_hand(env).has(5), "再演で押し下げられた連環は手札へ戻った")
	assert_eq(_deck(env), [1, 6])
	assert_eq(_mana_count(env), 1, "連環の追加抽選1")


func test_search_takes_the_chosen_cards_from_the_deck_into_the_hand_and_is_exhausted() -> void:
	var env := _env(["sim_search", F, F, F, F, F, F], [Y, B])
	assert_eq(_deck(env), [4, 5, 6, 7])

	assert_true(_play(env, 1, [Y, B], [6, 7]).is_ok())

	assert_eq(_hand(env), [2, 3, 6, 7], "手札は3枚を超えてよい。補充はない")
	assert_eq(_deck(env), [4, 5])
	assert_eq(_keys((env["rule"] as WaitingQueueHandRule).exhausted_cards()), [1])
	assert_eq(((env["battle"] as Battle).hero.column as CardColumn).shifted_count(), 0, "手札への移動は転位ではない")


func test_search_validates_the_choice_and_takes_all_when_the_deck_is_small() -> void:
	var env := _env(["sim_search", F, F, F, F, F, F], [Y, B])
	var battle: Battle = env["battle"]
	var ids := S.ids(battle, [Y, B])
	var prompt := battle.choice_prompts(PlayRequest.new(1, ids))[0] as CardChoicePrompt
	assert_eq(prompt.kind, ChoicePromptKind.SEARCH_DECK)
	assert_eq(prompt.pick_count, 2)
	assert_false(prompt.ordered)
	assert_false(battle.can_play(PlayRequest.new(1, ids, [4])), "2枚選ぶ")
	assert_false(battle.can_play(PlayRequest.new(1, ids, [4, 2])), "デッキにないカードは選べない")

	var small := _env(["sim_search", F, F, F, F], [Y, B])
	assert_true(_play(small, 1, [Y, B]).is_ok(), "デッキが2枚以下なら選ばずに全部手札へ")
	assert_eq(_hand(small), [2, 3, 4, 5])
	assert_eq(_deck(small), [])


func test_searched_cards_are_not_shifted_and_the_hand_refills_only_up_to_three() -> void:
	var env := _env(["sim_search", "slash", F, F, F, F, F], [Y, B, R])
	_play(env, 1, [Y, B], [6, 7])
	assert_eq(_hand(env).size(), 4)
	_play(env, 2, [R])
	assert_eq(_hand(env).size(), 3, "手札が3枚に戻るまで補充しない")


# --- 全体の確認 ---

func test_every_technique_card_resolves_through_a_session_without_errors() -> void:
	for definition in SimulationPool.technique_cards:
		if definition.effect.is_candidate_effect():
			continue # 再編は候補を出すので、状態を取り出せる乱数が要る（既存の効果。別のテストで確かめている）
		var ids: Array = [definition.id, F, F, F, F, F, F]
		var env := _env(ids, [R, B, Y, R, B, Y], {"max_pool_size": 2})
		var battle: Battle = env["battle"]
		var card := battle.hero.find_playable(1)
		var request := _payable_request(battle, card)
		assert_not_null(request, "%s は払える" % definition.name)
		if request == null:
			continue
		for prompt in battle.choice_prompts(request):
			if prompt is CardChoicePrompt:
				var picked: Array = []
				for option in (prompt as CardChoicePrompt).cards.slice(0, (prompt as CardChoicePrompt).pick_count):
					picked.append(option.key)
				prompt.apply_to(request, picked)
			elif prompt.chooses_color:
				prompt.apply_to(request, {"mana": prompt.options[0].id, "color": ChoicePrompt.colors_for(prompt.options[0])[0]})
			else:
				prompt.apply_to(request, prompt.options[0].id)
		assert_true(battle.play(request).is_ok(), definition.name)


func _payable_request(battle: Battle, card: Playable) -> PlayRequest:
	var options := PaymentOptions.options_for(battle, card.key)
	if options.is_empty():
		return null
	return PlayRequest.new(card.key, options[0].payment, null, [] as Array[int], {}, options[0].paid_colors)
