extends GutTest
## ターン進行。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")

const MIXED_BAG: Array[int] = [
	ManaColor.RED, ManaColor.BLUE, ManaColor.RED,
	ManaColor.RED, ManaColor.BLUE, ManaColor.RED,
	ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW,
]


func test_hero_goes_first_and_only_hero_has_drawn_at_start() -> void:
	var battle: Battle = S.create()

	assert_eq(battle.active_side, Side.HERO)
	assert_same(battle.active, battle.hero)
	assert_same(battle.opponent, battle.enemy)
	assert_eq(battle.hero.available_mana.size(), S.DRAW_COUNT)
	assert_true(battle.enemy.available_mana.is_empty())
	assert_eq(battle.enemy.bag.remaining_count(), 9)
	assert_null(battle.winner)
	assert_false(battle.is_over())


func test_ending_turn_alternates_and_the_new_side_draws_three() -> void:
	var battle: Battle = S.create()

	battle.end_turn([])

	assert_eq(battle.active_side, Side.ENEMY)
	assert_eq(battle.enemy.available_mana.size(), S.DRAW_COUNT)
	assert_true(battle.hero.available_mana.is_empty())
	battle.end_turn([])
	assert_eq(battle.active_side, Side.HERO)


func test_slash_spends_red_one_and_cannot_be_reused_in_the_same_turn(side: int = use_parameters([Side.HERO, Side.ENEMY])) -> void:
	var battle: Battle = S.create()
	if side == Side.ENEMY:
		battle.end_turn([])
	var attacker: Combatant = battle.active
	var target: Combatant = battle.opponent
	var red: Array[int] = S.ids(battle, [ManaColor.RED, ManaColor.RED])

	battle.play(PlayRequest.new(S.red1_damage6.id, [red[0]]))

	assert_eq(target.hp, S.HP - 6)
	assert_eq(attacker.available_mana.size(), 2)
	assert_true(attacker.is_used(S.red1_damage6.id))
	assert_false(battle.can_play(PlayRequest.new(S.red1_damage6.id, [red[1]])))
	assert_false(battle.play(PlayRequest.new(S.red1_damage6.id, [red[1]])).is_ok())
	assert_eq(target.hp, S.HP - 6)


func test_multiple_cards_can_be_played_in_one_turn_as_mana_allows() -> void:
	# 英雄の初手は 赤・青・赤。
	var battle: Battle = S.create(MIXED_BAG)

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))
	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))

	assert_eq(battle.enemy.hp, S.HP - 6)
	assert_eq(battle.hero.barrier, 6)
	assert_eq(battle.hero.available_mana.size(), 1)
	# 同じカード名でも別の個体（2枚目の防御）は使える。ただし青が尽きたので今は使えない。
	assert_false(battle.hero.is_used(S.second_blue1_barrier6.id))
	assert_false(battle.can_play(PlayRequest.new(S.second_blue1_barrier6.id, S.ids(battle, [ManaColor.RED]))))


func test_separate_individuals_of_the_same_card_can_each_be_used_once() -> void:
	var battle: Battle = S.create([ManaColor.BLUE, ManaColor.BLUE, ManaColor.RED])
	var blue: Array[int] = S.ids(battle, [ManaColor.BLUE, ManaColor.BLUE])

	battle.play(PlayRequest.new(S.blue1_barrier6.id, [blue[0]]))
	battle.play(PlayRequest.new(S.second_blue1_barrier6.id, [blue[1]]))

	assert_eq(battle.hero.barrier, 12)


func test_used_state_resets_at_the_next_own_turn_start() -> void:
	var battle: Battle = S.create()
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	battle.end_turn([])

	# 相手ターン中は英雄の使用済み状態が残っている。
	assert_true(battle.hero.is_used(S.red1_damage6.id))
	battle.end_turn([])
	assert_false(battle.hero.is_used(S.red1_damage6.id))


# 手札の枚数・抽選数・プール上限は陣営ごとの値で、戦闘の共通土台は決まった値を持たない。
func test_battle_cannot_start_without_playables() -> void:
	var empty: Array[Playable] = []
	assert_null(Battle.start(CombatantSetup.new(S.HP, empty, S.STANDARD_BAG, S.DRAW_COUNT, S.MAX_POOL_SIZE), S.setup(), S.ScriptedRandom.new()))
	var with_null: Array[Playable] = [S.red1_damage6, null]
	assert_null(Battle.start(CombatantSetup.new(S.HP, with_null, S.STANDARD_BAG, S.DRAW_COUNT, S.MAX_POOL_SIZE), S.setup(), S.ScriptedRandom.new()))
	assert_push_error_count(2)


func test_battle_cannot_start_with_draw_count_below_one_or_negative_pool() -> void:
	assert_null(Battle.start(CombatantSetup.new(S.HP, S.hand(), S.STANDARD_BAG, 0, S.MAX_POOL_SIZE), S.setup(), S.ScriptedRandom.new()))
	assert_null(Battle.start(CombatantSetup.new(S.HP, S.hand(), S.STANDARD_BAG, S.DRAW_COUNT, -1), S.setup(), S.ScriptedRandom.new()))
	assert_push_error_count(2)


func test_battle_cannot_start_with_duplicate_instance_ids_in_hand() -> void:
	# 定義が違っても、個体IDが同じなら同じ1枚とみなす。
	var duplicated := CardInstance.new(S.red1_damage6.id, S.blue1_barrier6_definition, false)
	var cards: Array[Playable] = [S.red1_damage6, S.red2_damage14, S.blue1_barrier6, S.yellow_any_no_effect, duplicated]

	assert_null(Battle.start(CombatantSetup.new(S.HP, cards, S.STANDARD_BAG, S.DRAW_COUNT, S.MAX_POOL_SIZE), S.setup(), S.ScriptedRandom.new()))
	assert_push_error_count(1)


func test_battle_cannot_start_with_hp_zero_or_less() -> void:
	assert_null(Battle.start(S.setup([], 0), S.setup(), S.ScriptedRandom.new()))
	assert_push_error_count(1)
