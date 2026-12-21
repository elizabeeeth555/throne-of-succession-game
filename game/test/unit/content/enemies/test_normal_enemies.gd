extends GutTest
## 通常敵3種（褪彩の呪術師・灰壁の守衛・赤錆の処刑人）の値・固有行動・行動の選び方（SPEC M4-ENEMY-001）。期待値はSPECの表から独立に書く。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")

const T = preload("res://test/unit/content/content_test_support.gd")

const R = ManaColor.RED
const B = ManaColor.BLUE
const Y = ManaColor.YELLOW


func _def(id: String) -> EnemyDefinition:
	return EnemyCatalog.find(id)


## 敵の自ターンの途中。英雄はHP40・バリア0で、英雄のプール（hero_pool）を指定できる。carried は敵の持ち越しマナ。
func _turn(id: String, available: Array, carried: Array = [], hero_pool: Array = [], hero_barrier: int = 0) -> Battle:
	var setup: CombatantSetup = _def(id).setup
	var builder := Builder.new()
	builder.active_side = Side.ENEMY
	builder.hero = Builder.CombatantState.new({"pool": hero_pool, "barrier": hero_barrier})
	builder.enemy = Builder.CombatantState.new({
		"hp": setup.hp,
		"hand": setup.playables,
		"available": available,
		"carried": carried,
		"draw_count": maxi(setup.draw_count, available.size()),
		"max_pool_size": maxi(setup.max_pool_size, carried.size()),
		"bag_composition": setup.bag_composition,
		"reveal_bag_sequence": setup.reveal_bag_sequence,
	})
	return builder.build()


func _bag(id: String) -> Array:
	var bag: Array = _def(id).setup.bag_composition.duplicate()
	bag.sort()
	return bag


## 敵の行動の選び方が選んだ手を使う。
func _use(battle: Battle, enemy_id: String) -> PlayOutcome:
	var request: PlayRequest = _def(enemy_id).strategy.choose_next_play(battle)
	assert_not_null(request)
	return battle.play(request)


func test_the_values_follow_the_spec() -> void:
	# [ID, 名前, HP, 袋, 抽選, プール, 行動数]
	var cases: Array = [
		[EnemyRoster.FADED_HEXER, "褪彩の呪術師", 30, [R, B, Y], 1, 1, 4],
		[EnemyRoster.ASH_WALL_WARDEN, "灰壁の守衛", 34, [R, R, B, B], 2, 0, 3],
		[EnemyRoster.RUST_EXECUTIONER, "赤錆の処刑人", 36, [R, R, R], 1, 1, 1],
	]
	for c in cases:
		var definition: EnemyDefinition = _def(c[0])
		var setup: CombatantSetup = definition.setup
		var bag: Array = c[3].duplicate()
		bag.sort()

		assert_eq(definition.name, c[1])
		assert_eq(setup.hp, c[2], c[1])
		assert_eq(_bag(c[0]), bag, c[1])
		assert_eq(setup.draw_count, c[4], c[1])
		assert_eq(setup.max_pool_size, c[5], c[1])
		assert_eq(setup.playables.size(), c[6], c[1])
		# 敵の袋の抽選順（順列）は新しい敵にも公開する。
		assert_true(setup.reveal_bag_sequence, c[1])
		for playable in setup.playables:
			assert_true(playable is EnemyAction)
			assert_eq((playable as EnemyAction).usage_limit, UsageLimit.REPEATABLE)


func test_the_enemy_mana_sequence_is_revealed_for_the_new_enemies() -> void:
	for id in [EnemyRoster.FADED_HEXER, EnemyRoster.ASH_WALL_WARDEN, EnemyRoster.RUST_EXECUTIONER]:
		var battle := Battle.start(S.setup(), _def(id).setup, DeterministicRandom.from_seed(3))

		assert_true(battle.enemy.bag.is_sequence_revealed, id)
		# 公開される順列は、今の自ターンで引いた分を除いた残りで、袋の構成の色の組に収まる。
		var rest: Array = battle.enemy.bag.upcoming_sequence().duplicate()
		var drawn: Array = battle.enemy.available_mana.map(func(mana: Mana) -> int: return mana.color)
		var all: Array = rest + drawn
		all.sort()
		assert_eq(all, _bag(id), id)


func test_hexer_actions_deal_the_spec_damage_and_barrier() -> void:
	# [行動ID, 払う色, 英雄の被ダメージ, 敵のバリア]
	var cases: Array = [
		["faded_hexer.strike", [R], 7, 0],
		["faded_hexer.guard", [B], 0, 5],
		["faded_hexer.hex", [Y], 3, 0],
		["faded_hexer.hex_surge", [R, Y], 11, 0],
	]
	for c in cases:
		var battle: Battle = _turn(EnemyRoster.FADED_HEXER, c[1])
		var outcome: PlayOutcome = battle.play(PlayRequest.new(c[0], S.ids(battle, c[1])))

		assert_true(outcome.is_ok(), c[0])
		assert_eq(battle.hero.hp, S.HP - c[2], c[0])
		assert_eq(battle.enemy.barrier, c[3], c[0])


func test_hexer_pool_break_actions_destroy_one_hero_pool_mana_chosen_from_the_legal_ones() -> void:
	for case in [["faded_hexer.hex", [Y], 3], ["faded_hexer.hex_surge", [R, Y], 11]]:
		var battle: Battle = _turn(EnemyRoster.FADED_HEXER, case[1], [], [B, R])
		var request := PlayRequest.new(case[0], S.ids(battle, case[1]))

		var prompts: Array[ChoicePrompt] = battle.choice_prompts(request)
		assert_eq(prompts.size(), 1)
		assert_eq(S.ids_of(prompts[0].options), S.ids_of(battle.hero.pool))
		# 選ばずに使う・プールにない個体は使えない。
		assert_false(battle.can_play(request))
		assert_false(battle.can_play(PlayRequest.new(case[0], request.payment, 9999)))

		var target: Mana = battle.hero.pool[1]
		assert_true(battle.play(PlayRequest.new(case[0], request.payment, target.id)).is_ok())
		assert_eq(battle.hero.hp, S.HP - case[2])
		assert_eq(battle.hero.pool.size(), 1)
		assert_eq(battle.hero.pool[0].color, B)


func test_hexer_damage_resolves_and_only_the_destruction_is_skipped_when_the_hero_pool_is_empty() -> void:
	for case in [["faded_hexer.hex", [Y], 3], ["faded_hexer.hex_surge", [R, Y], 11]]:
		var battle: Battle = _turn(EnemyRoster.FADED_HEXER, case[1])
		var request := PlayRequest.new(case[0], S.ids(battle, case[1]))

		assert_eq(battle.choice_prompts(request).size(), 0)
		assert_true(battle.play(request).is_ok())
		assert_eq(battle.hero.hp, S.HP - case[2])
		assert_eq(battle.enemy.barrier, 0)
		# 空のプールに選択を付けるのは不正。
		var again: Battle = _turn(EnemyRoster.FADED_HEXER, case[1])
		assert_false(again.can_play(PlayRequest.new(case[0], S.ids(again, case[1]), 1)))


func test_hexer_damage_is_absorbed_by_barrier_but_the_pool_is_still_destroyed() -> void:
	var battle: Battle = _turn(EnemyRoster.FADED_HEXER, [], [Y], [R], 10)

	assert_true(_use(battle, EnemyRoster.FADED_HEXER).is_ok())

	assert_eq(battle.hero.hp, S.HP)
	assert_eq(battle.hero.barrier, 7)
	assert_eq(battle.hero.pool.size(), 0)


func test_hexer_prefers_the_combined_action_and_the_strategy_chooses_a_legal_pool_mana() -> void:
	var battle: Battle = _turn(EnemyRoster.FADED_HEXER, [R], [Y], [B, B])
	var before: String = S.snapshot(battle)

	var request: PlayRequest = _def(EnemyRoster.FADED_HEXER).strategy.choose_next_play(battle)

	assert_eq(request.playable, "faded_hexer.hex_surge")
	assert_true(battle.can_play(request))
	assert_true(S.ids_of(battle.hero.pool).has(request.choice))
	assert_eq(S.snapshot(battle), before)


func test_hexer_repeats_actions_while_mana_allows() -> void:
	var battle: Battle = _turn(EnemyRoster.FADED_HEXER, [R], [R])

	assert_true(_use(battle, EnemyRoster.FADED_HEXER).is_ok())
	assert_true(_use(battle, EnemyRoster.FADED_HEXER).is_ok())

	assert_eq(battle.hero.hp, S.HP - 14)
	assert_null(_def(EnemyRoster.FADED_HEXER).strategy.choose_next_play(battle))


func test_hexer_holds_a_lone_yellow_draw_in_its_pool_and_uses_it_with_the_next_red() -> void:
	var strategy: EnemyStrategy = _def(EnemyRoster.FADED_HEXER).strategy
	var battle: Battle = _turn(EnemyRoster.FADED_HEXER, [Y])

	assert_null(strategy.choose_next_play(battle))
	var saves: Array[int] = strategy.choose_pool_saves(battle)
	assert_eq(saves, [battle.enemy.available_mana[0].id])
	assert_eq(battle.end_turn(saves), "")
	assert_eq(battle.enemy.pool.size(), 1)

	# 赤だけを引いた単色の行動は、持ち越しの黄がなければ使う（赤・青は保存せず使う）。
	for color in [R, B]:
		var other: Battle = _turn(EnemyRoster.FADED_HEXER, [color])
		assert_not_null(strategy.choose_next_play(other))


func test_hexer_never_saves_carried_mana_and_saves_within_the_pool_limit() -> void:
	var strategy: EnemyStrategy = _def(EnemyRoster.FADED_HEXER).strategy
	# 持ち越しの黄＋青の抽選：青のバリアを使い、持ち越しの黄は黄の行動で使う。残りは保存できない。
	var battle: Battle = _turn(EnemyRoster.FADED_HEXER, [B], [Y])
	while strategy.choose_next_play(battle) != null:
		assert_true(battle.play(strategy.choose_next_play(battle)).is_ok())
	var saves: Array[int] = strategy.choose_pool_saves(battle)
	assert_true(saves.size() <= 1)
	assert_eq(battle.end_turn(saves), "")


func test_warden_actions_deal_the_spec_damage_and_barrier() -> void:
	# [行動ID, 払う色, 英雄の被ダメージ, 敵のバリア]
	var cases: Array = [
		["ash_wall_warden.smash", [R, R], 10, 0],
		["ash_wall_warden.brace", [R, B], 6, 2],
		["ash_wall_warden.wall", [B, B], 0, 6],
	]
	for c in cases:
		var battle: Battle = _turn(EnemyRoster.ASH_WALL_WARDEN, c[1])

		assert_true(battle.play(PlayRequest.new(c[0], S.ids(battle, c[1]))).is_ok(), c[0])
		assert_eq(battle.hero.hp, S.HP - c[2], c[0])
		assert_eq(battle.enemy.barrier, c[3], c[0])


func test_warden_has_no_single_color_action_and_always_acts_once_with_any_two_draws() -> void:
	var strategy: EnemyStrategy = _def(EnemyRoster.ASH_WALL_WARDEN).strategy
	for color in [R, B]:
		assert_null(strategy.choose_next_play(_turn(EnemyRoster.ASH_WALL_WARDEN, [color])))
	for case in [[[R, R], "ash_wall_warden.smash"], [[R, B], "ash_wall_warden.brace"], [[B, B], "ash_wall_warden.wall"]]:
		var battle: Battle = _turn(EnemyRoster.ASH_WALL_WARDEN, case[0])
		assert_eq(strategy.choose_next_play(battle).playable, case[1])
		battle.play(strategy.choose_next_play(battle))
		assert_null(strategy.choose_next_play(battle))
	# プール上限0なので何も保存しない。
	assert_eq(strategy.choose_pool_saves(_turn(EnemyRoster.ASH_WALL_WARDEN, [R])), [])


func test_executioner_deals_12_with_two_reds_and_has_no_single_color_action() -> void:
	var strategy: EnemyStrategy = _def(EnemyRoster.RUST_EXECUTIONER).strategy
	var battle: Battle = _turn(EnemyRoster.RUST_EXECUTIONER, [R, R])

	assert_true(battle.play(strategy.choose_next_play(battle)).is_ok())
	assert_eq(battle.hero.hp, S.HP - 12)
	assert_eq(battle.enemy.barrier, 0)
	assert_null(strategy.choose_next_play(_turn(EnemyRoster.RUST_EXECUTIONER, [R])))
	# 赤2個を2回払える赤4個はないが、持ち越し1＋抽選1で1回使える。
	var carried: Battle = _turn(EnemyRoster.RUST_EXECUTIONER, [R], [R])
	assert_true(carried.play(strategy.choose_next_play(carried)).is_ok())
	assert_eq(carried.hero.hp, S.HP - 12)


func test_executioner_saves_a_lone_red_and_acts_next_turn() -> void:
	var strategy: EnemyStrategy = _def(EnemyRoster.RUST_EXECUTIONER).strategy
	var battle: Battle = _turn(EnemyRoster.RUST_EXECUTIONER, [R])

	assert_null(strategy.choose_next_play(battle))
	var saves: Array[int] = strategy.choose_pool_saves(battle)
	assert_eq(saves.size(), 1)
	assert_eq(battle.end_turn(saves), "")
	assert_eq(battle.enemy.pool.size(), 1)


func test_every_normal_enemy_finishes_full_battles_against_each_style_and_uses_its_actions() -> void:
	# 英雄は3流派の初期デッキで戦い、敵は行動の選び方だけで動く。決着まで通し、各敵が全部の固有行動を使うことを確かめる。
	var expected: Dictionary = {
		EnemyRoster.SOOT_BLADE_SENTRY: ["soot_blade_sentry.strike", "soot_blade_sentry.guard"],
		EnemyRoster.FADED_HEXER: ["faded_hexer.hex_surge", "faded_hexer.strike", "faded_hexer.guard", "faded_hexer.hex"],
		EnemyRoster.ASH_WALL_WARDEN: ["ash_wall_warden.smash", "ash_wall_warden.brace", "ash_wall_warden.wall"],
		EnemyRoster.RUST_EXECUTIONER: ["rust_executioner.execute"],
	}
	for id in expected:
		var definition: EnemyDefinition = _def(id)
		var acted: Dictionary = {}
		var hero_won: bool = false
		for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
			for seed_value in range(1, 21):
				var battle := Battle.start(T.hero_setup(style), definition.setup, DeterministicRandom.from_seed(seed_value))
				var steps: int = 0
				while not battle.is_over() and steps < 800:
					steps += 1
					if battle.active_side == Side.HERO:
						T.hero_step(battle)
						continue
					var result: EnemyStepResult = EnemyTurn.step(battle, definition.strategy)
					assert_ne(result.kind, EnemyStepResult.FAILED, result.error)
					if result.kind == EnemyStepResult.PLAYED:
						acted[(result.record.used as EnemyAction).id] = true
				assert_true(battle.is_over(), "%s style %d seed %d" % [definition.name, style, seed_value])
				hero_won = hero_won or battle.winner == Side.HERO
		for action_id in expected[id]:
			assert_true(acted.has(action_id), "%s が %s を使わなかった" % [definition.name, action_id])
		assert_true(hero_won, definition.name)
