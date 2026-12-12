extends GutTest
## 支払い。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")


func test_color_slot_can_only_be_met_by_the_same_color() -> void:
	var battle: Battle = S.create([ManaColor.BLUE, ManaColor.YELLOW, ManaColor.RED])

	assert_false(battle.can_play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.BLUE]))))
	assert_false(battle.can_play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.YELLOW]))))
	assert_true(battle.can_play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED]))))
	# 赤1個では赤2枠を満たせない。
	assert_false(battle.can_play(PlayRequest.new(S.red2_damage14.id, S.ids(battle, [ManaColor.RED, ManaColor.BLUE]))))


func test_any_slot_is_met_by_any_color_and_uses_a_different_individual(any_color: int = use_parameters([ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW])) -> void:
	var battle: Battle = S.create([ManaColor.YELLOW, any_color, ManaColor.RED])
	var yellow: int = battle.hero.available_mana[0].id
	var other: int = battle.hero.available_mana[1].id

	battle.play(PlayRequest.new(S.yellow_any_no_effect.id, [yellow, other]))

	assert_true(battle.hero.is_used(S.yellow_any_no_effect.id))
	assert_eq(S.colors_of(battle.hero.available_mana), [ManaColor.RED])


func test_one_yellow_cannot_meet_both_the_yellow_and_any_slots() -> void:
	var battle: Battle = S.create([ManaColor.YELLOW, ManaColor.RED, ManaColor.BLUE])
	var yellow: int = S.ids(battle, [ManaColor.YELLOW])[0]

	assert_false(battle.can_play(PlayRequest.new(S.yellow_any_no_effect.id, [yellow])))
	assert_false(battle.can_play(PlayRequest.new(S.yellow_any_no_effect.id, [yellow, yellow])))
	assert_false(battle.can_play(PlayRequest.new(S.yellow_any_no_effect.id, S.ids(battle, [ManaColor.RED, ManaColor.BLUE]))))


func test_payment_is_assigned_to_printed_cost_slots_left_to_right() -> void:
	var battle: Battle = S.create([ManaColor.RED, ManaColor.YELLOW, ManaColor.BLUE])
	var red: int = S.ids(battle, [ManaColor.RED])[0]
	var yellow: int = S.ids(battle, [ManaColor.YELLOW])[0]

	# 1枠目は黄枠なので、赤を先に並べた指定は不正。
	assert_false(battle.can_play(PlayRequest.new(S.yellow_any_no_effect.id, [red, yellow])))
	var outcome: PlayOutcome = battle.play(PlayRequest.new(S.yellow_any_no_effect.id, [yellow, red]))

	assert_eq(S.ids_of(outcome.paid), [yellow, red])


# 枠数の不一致・重複ID・存在しないID・色の不一致・使用済みの再使用など、確定できない指定では袋・乱数・状態を変えない。
func test_invalid_payment_fails_and_changes_neither_state_nor_bag_nor_random() -> void:
	var random := S.ScriptedRandom.new()
	var battle: Battle = S.create([ManaColor.YELLOW, ManaColor.RED, ManaColor.BLUE], [], S.HP, S.HP, random)
	var mana: Array[Mana] = battle.hero.available_mana
	var yellow: int = mana[0].id
	var red: int = mana[1].id
	var blue: int = mana[2].id
	var before: String = S.snapshot(battle)
	var calls: int = random.calls
	var missing: int = 999
	var invalid: Array = [[], [yellow], [yellow, yellow], [yellow, missing], [red, blue], [yellow, red, blue]]

	for ids: Array in invalid:
		var payment: Array[int] = []
		payment.assign(ids)
		assert_false(battle.can_play(PlayRequest.new(S.yellow_any_no_effect.id, payment)))
		assert_false(battle.play(PlayRequest.new(S.yellow_any_no_effect.id, payment)).is_ok())
	# 手札にない個体。
	assert_false(battle.play(PlayRequest.new(999, [red])).is_ok())
	assert_eq(S.snapshot(battle), before)
	assert_eq(random.calls, calls)

	# 不正な指定の後でも、正しい指定なら使える。使用後の再使用指定も状態を変えない。
	assert_true(battle.play(PlayRequest.new(S.yellow_any_no_effect.id, [yellow, red])).is_ok())
	var after_play: String = S.snapshot(battle)
	assert_false(battle.play(PlayRequest.new(S.yellow_any_no_effect.id, [blue, blue])).is_ok())
	assert_eq(S.snapshot(battle), after_play)


# can_play は判定だけで状態を変えない
func test_can_play_never_changes_state_or_random_for_valid_or_invalid_requests() -> void:
	var random := S.ScriptedRandom.new()
	var battle: Battle = S.create([ManaColor.RED, ManaColor.YELLOW, ManaColor.BLUE], [], S.HP, S.HP, random)
	var mana: Array[Mana] = battle.hero.available_mana
	var red: int = mana[0].id
	var yellow: int = mana[1].id
	var blue: int = mana[2].id
	battle.play(PlayRequest.new(S.blue1_barrier6.id, [blue]))
	var before: String = S.snapshot(battle)
	var calls: int = random.calls
	var missing: int = 999
	var not_in_hand: int = 999
	var cases: Array = [
		[S.red1_damage6.id, [red], true],
		[S.yellow_any_no_effect.id, [yellow, red], true],
		[S.red1_damage6.id, [yellow], false],
		[S.red1_damage6.id, [red, yellow], false],
		[S.red2_damage14.id, [red, red], false],
		[S.yellow_any_no_effect.id, [red, yellow], false],
		[S.blue1_barrier6.id, [blue], false],
		[S.second_blue1_barrier6.id, [red], false],
		[S.red1_damage6.id, [missing], false],
		[not_in_hand, [red], false],
	]

	for round in 3:
		for entry: Array in cases:
			var payment: Array[int] = []
			payment.assign(entry[1])
			assert_eq(battle.can_play(PlayRequest.new(entry[0], payment)), entry[2])

	assert_eq(S.snapshot(battle), before)
	assert_eq(random.calls, calls)
	# 判定しただけで使用済みにならないので、そのまま使える。
	assert_true(battle.play(PlayRequest.new(S.red1_damage6.id, [red])).is_ok())


func test_mana_used_for_payment_cannot_be_used_for_another_card() -> void:
	var battle: Battle = S.create()
	var red: int = S.ids(battle, [ManaColor.RED])[0]
	battle.play(PlayRequest.new(S.red1_damage6.id, [red]))

	assert_false(battle.can_play(PlayRequest.new(S.red2_damage14.id, [red, S.ids(battle, [ManaColor.RED])[0]])))


func test_opponents_mana_cannot_pay() -> void:
	var battle: Battle = S.create()
	var hero_red: int = S.ids(battle, [ManaColor.RED])[0]
	battle.end_turn([])

	assert_false(battle.can_play(PlayRequest.new(S.red1_damage6.id, [hero_red])))
