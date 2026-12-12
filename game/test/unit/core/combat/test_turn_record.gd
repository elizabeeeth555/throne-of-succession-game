extends GutTest
## ターン内の履歴（刻印の条件の判定に使う情報）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


func _texts(results: Array) -> Array:
	return results.map(func(r: DamageResult) -> String: return str(r))


func test_records_the_card_instance_kind_and_paid_mana_in_the_order_used() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"carried": [ManaColor.YELLOW], "available": [ManaColor.RED, ManaColor.BLUE]})
	var battle: Battle = builder.build()
	var red: Array[int] = S.ids(battle, [ManaColor.RED])
	var blue: Array[int] = S.ids(battle, [ManaColor.BLUE])
	var carried_yellow: Mana = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.is_carried)[0]

	battle.play(PlayRequest.new(S.blue1_barrier6.id, blue))
	battle.play(PlayRequest.new(S.yellow_any_no_effect.id, [carried_yellow.id, red[0]]))

	var plays: Array[PlayRecord] = battle.hero.turn_record.plays
	assert_eq(plays.size(), 2)
	assert_same(plays[0].used, S.blue1_barrier6)
	assert_eq(plays[0].kind(), CardKind.DEFENSE)
	assert_eq(S.ids_of(plays[0].paid), blue)
	# テスト用の防御カードも0のダメージを適用する効果なので、0の結果が1件残る。
	assert_eq(_texts(plays[0].body_damage), _texts([DamageResult.new(0, 0, 0)]))
	assert_same(plays[1].used, S.yellow_any_no_effect)
	assert_eq(plays[1].kind(), CardKind.SUPPORT)
	# 支払いは印字コストの左から右の順で、色と持ち越し分か（プール由来）を含む。
	assert_eq(plays[1].paid.map(func(m: Mana) -> Array: return [m.id, m.color, m.is_carried]),
		[[carried_yellow.id, ManaColor.YELLOW, true], [red[0], ManaColor.RED, false]])
	assert_true(battle.enemy.turn_record.plays.is_empty())


func test_separate_individuals_of_the_same_kind_are_told_apart_but_share_the_kind_id() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.BLUE, ManaColor.BLUE]})
	var battle: Battle = builder.build()
	var blue: Array[int] = S.ids(battle, [ManaColor.BLUE, ManaColor.BLUE])

	battle.play(PlayRequest.new(S.blue1_barrier6.id, [blue[0]]))
	battle.play(PlayRequest.new(S.second_blue1_barrier6.id, [blue[1]]))

	var plays: Array[PlayRecord] = battle.hero.turn_record.plays
	assert_eq(plays.map(func(p: PlayRecord) -> int: return p.used.id), [S.blue1_barrier6.id, S.second_blue1_barrier6.id])
	assert_eq(plays[0].used.definition.id, S.blue1_barrier6_definition.id)
	assert_eq(plays[1].used.definition.id, S.blue1_barrier6_definition.id)


func test_records_body_damage_results_in_the_order_applied() -> void:
	var created: Dictionary = S.create_with_effect(
		S.ActionEffect.new(func(context: EffectContext) -> void:
			context.deal_damage(5, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
			context.deal_damage(3, DamageOrigin.DIRECT, DamageMitigation.IGNORE_BARRIER)
			context.gain_barrier(2)),
		Builder.CombatantState.new({"barrier": 4}))
	var battle: Battle = created["battle"]

	S.play_scripted(battle, created["card"])

	var plays: Array[PlayRecord] = battle.hero.turn_record.plays
	assert_eq(plays.size(), 1)
	assert_eq(_texts(plays[0].body_damage), _texts([DamageResult.new(4, 1, 0), DamageResult.new(0, 3, 0)]))


# 「連斬」は直接ダメージだけを数えるので、独立のダメージは本体のダメージに記録しない。
func test_body_damage_records_only_direct_damage() -> void:
	var created: Dictionary = S.create_with_effect(S.ActionEffect.new(func(context: EffectContext) -> void:
		context.deal_damage(4, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
		context.deal_damage(3, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)))
	var battle: Battle = created["battle"]

	S.play_scripted(battle, created["card"])

	assert_eq(battle.enemy.hp, S.HP - 7)
	var plays: Array[PlayRecord] = battle.hero.turn_record.plays
	assert_eq(plays.size(), 1)
	assert_eq(_texts(plays[0].body_damage), _texts([DamageResult.new(0, 4, 0)]))


func test_barrier_gained_is_added_to_the_total_each_time() -> void:
	var created: Dictionary = S.create_with_effect(S.ActionEffect.new(func(context: EffectContext) -> void:
		context.gain_barrier(3)
		context.gain_barrier(5)))
	var battle: Battle = created["battle"]

	S.play_scripted(battle, created["card"])

	assert_eq(battle.hero.turn_record.barrier_gained, 8)
	assert_eq(battle.hero.barrier, 8)
	assert_eq(battle.enemy.turn_record.barrier_gained, 0)


# 「鉄壁」は自ターン中に得た合計で判定するので、今のバリア残量とは別に持つ。
func test_barrier_gained_total_does_not_shrink_when_the_barrier_is_cut_and_resets_at_the_owners_next_turn_start() -> void:
	# 乱数が常に0なので、敵は標準の袋の先頭から赤を引く。
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.BLUE]})
	var battle: Battle = builder.build()
	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))
	battle.end_turn([])

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.hero.barrier, 0)
	assert_eq(battle.hero.turn_record.barrier_gained, 6)
	battle.end_turn([])
	assert_eq(battle.hero.turn_record.barrier_gained, 0)


func test_damage_that_decided_the_battle_is_recorded_and_damage_not_applied_after_it_is_not() -> void:
	var created: Dictionary = S.create_with_effect(
		S.ActionEffect.new(func(context: EffectContext) -> void:
			context.deal_damage(10, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
			context.deal_damage(5, DamageOrigin.DIRECT, DamageMitigation.NORMAL)),
		Builder.CombatantState.new({"hp": 10}))
	var battle: Battle = created["battle"]

	S.play_scripted(battle, created["card"])

	assert_true(battle.is_over())
	var plays: Array[PlayRecord] = battle.hero.turn_record.plays
	assert_eq(plays.size(), 1)
	assert_eq(_texts(plays[0].body_damage), _texts([DamageResult.new(0, 10, 0)]))


func test_requests_that_could_not_be_used_are_not_recorded() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED]})
	var battle: Battle = builder.build()
	var red: Array[int] = S.ids(battle, [ManaColor.RED])

	assert_false(battle.can_play(PlayRequest.new(S.blue1_barrier6.id, red)))
	assert_false(battle.play(PlayRequest.new(S.blue1_barrier6.id, red)).is_ok())

	assert_true(battle.hero.turn_record.plays.is_empty())


# 履歴は持ち主の次の自ターン開始で消す。相手ターンの間は残る。
func test_history_stays_through_the_opponents_turn_and_clears_at_the_owners_next_turn_start() -> void:
	var battle: Battle = S.create()
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))
	var hero_plays: Array[PlayRecord] = battle.hero.turn_record.plays

	battle.end_turn([])

	assert_eq(battle.active_side, Side.ENEMY)
	assert_eq(battle.hero.turn_record.plays, hero_plays)
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))
	assert_eq(battle.enemy.turn_record.plays.size(), 1)
	battle.end_turn([])
	assert_eq(battle.active_side, Side.HERO)
	assert_true(battle.hero.turn_record.plays.is_empty())
	assert_eq(battle.enemy.turn_record.plays.size(), 1)
	battle.end_turn([])
	assert_true(battle.enemy.turn_record.plays.is_empty())
