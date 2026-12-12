extends GutTest
## 待機効果の共通の仕組み：同名の待機効果・2段目・期限・値の修正と消費・受けたダメージ・自ターン開始。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const P = preload("res://test/unit/core/combat/pending_effect_test_support.gd")

const WATCH: String = "test_watch"
const SECOND_STAGE: String = "test_watch_second"


## 赤1で使う、テスト用の効果のカード。
func _card(id: int, effect: CardEffect) -> CardInstance:
	var cost: Array[int] = [CostSlot.RED]
	return CardInstance.new(id, CardDefinition.create("test_pending_card%d" % id, "テスト用%d" % id, CardKind.SUPPORT, CardStyle.COMMON, cost, effect), false)


## 英雄の自ターンの途中から始める。手札はテスト用の5枚に extra を足したもの。
func _hero_turn(extra: Array, available: Array, hero_pending: Array = [], enemy: Variant = null, random: RandomSource = null) -> Battle:
	var hand_cards: Array[Playable] = S.hand()
	hand_cards.append_array(extra)
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hand": hand_cards, "available": available, "pending_effects": hero_pending})
	builder.enemy = enemy if enemy != null else Builder.CombatantState.new()
	builder.random = random if random != null else S.ScriptedRandom.new()
	return builder.build()


func _play_red(battle: Battle, card: CardInstance) -> void:
	battle.play(PlayRequest.new(card.id, S.ids(battle, [ManaColor.RED])))


func _keys(effects: Array) -> Array:
	return effects.map(func(e: PendingEffect) -> String: return e.key())


# ---- 同名の待機効果（共通の合法性判定） ----

func test_pending_only_card_cannot_be_used_while_a_same_name_effect_remains_and_state_is_unchanged() -> void:
	var card := _card(10, P.PendingSourceEffect.new(WATCH, 0, func() -> PendingEffect: return P.TestPending.new(WATCH)))
	var remaining := P.TestPending.new(WATCH)
	var battle: Battle = _hero_turn([card], [ManaColor.RED], [remaining])
	var request := PlayRequest.new(card.id, S.ids(battle, [ManaColor.RED]))
	var before: String = S.snapshot(battle)

	assert_false(battle.can_play(request))
	assert_false(battle.play(request).is_ok())

	assert_eq(S.snapshot(battle), before)
	assert_eq(battle.hero.pending_effects.size(), 1)
	assert_same(battle.hero.pending_effects[0], remaining)


func test_card_with_an_immediate_effect_can_be_used_while_a_same_name_effect_remains_and_only_resolves_the_immediate_effect() -> void:
	# 残っている待機効果と、カードが付けようとする待機効果は期限が違う。上書き・期限の延長がないことを確かめる。
	var remaining := P.TestPending.new(WATCH, PendingEffectExpiry.NEXT_OPPONENT_TURN_END)
	var effect := P.PendingSourceEffect.new(WATCH, 4, func() -> PendingEffect: return P.TestPending.new(WATCH, PendingEffectExpiry.OWNER_NEXT_TURN_START))
	var card := _card(10, effect)
	var battle: Battle = _hero_turn([card], [ManaColor.RED], [remaining])

	_play_red(battle, card)

	assert_eq(battle.hero.barrier, 4)
	assert_true(battle.hero.is_used(card.id))
	assert_false(effect.last_attached)
	assert_eq(battle.hero.pending_effects.size(), 1)
	assert_same(battle.hero.pending_effects[0], remaining)


func test_attaches_the_pending_effect_when_there_is_no_same_name_effect() -> void:
	var effect := P.PendingSourceEffect.new(WATCH, 0, func() -> PendingEffect: return P.TestPending.new(WATCH))
	var card := _card(10, effect)
	var battle: Battle = _hero_turn([card], [ManaColor.RED])

	_play_red(battle, card)

	assert_true(effect.last_attached)
	assert_eq(_keys(battle.hero.pending_effects), [WATCH])


func test_second_stage_effect_has_another_key_so_it_is_not_counted_as_same_name() -> void:
	var effect := P.PendingSourceEffect.new(WATCH, 0, func() -> PendingEffect: return P.TestPending.new(WATCH))
	var card := _card(10, effect)
	var battle: Battle = _hero_turn([card], [ManaColor.RED], [P.TestPending.new(SECOND_STAGE)])

	assert_true(battle.can_play(PlayRequest.new(card.id, S.ids(battle, [ManaColor.RED]))))
	_play_red(battle, card)

	assert_true(effect.last_attached)
	assert_eq(_keys(battle.hero.pending_effects), [SECOND_STAGE, WATCH])


func test_the_opponents_effect_with_the_same_key_is_not_counted_for_my_card() -> void:
	var effect := P.PendingSourceEffect.new(WATCH, 0, func() -> PendingEffect: return P.TestPending.new(WATCH))
	var card := _card(10, effect)
	var pending: Array[PendingEffect] = [P.TestPending.new(WATCH)]
	var battle: Battle = _hero_turn([card], [ManaColor.RED], [], Builder.CombatantState.new({"pending_effects": pending}))

	_play_red(battle, card)

	assert_true(effect.last_attached)
	assert_eq(battle.hero.pending_effects.size(), 1)


func test_an_effect_with_another_key_than_declared_cannot_be_attached() -> void:
	var card := _card(10, P.PendingSourceEffect.new(WATCH, 0, func() -> PendingEffect: return P.TestPending.new(SECOND_STAGE)))
	var battle: Battle = _hero_turn([card], [ManaColor.RED])

	_play_red(battle, card)

	assert_push_error_count(1)
	assert_true(battle.hero.pending_effects.is_empty())


func test_an_effect_that_did_not_declare_a_pending_effect_cannot_attach_one() -> void:
	var card := _card(10, S.ActionEffect.new(func(context: EffectContext) -> void: context.add_pending_effect(P.TestPending.new(WATCH))))
	var battle: Battle = _hero_turn([card], [ManaColor.RED])

	_play_red(battle, card)

	assert_push_error_count(1)
	assert_true(battle.hero.pending_effects.is_empty())


func test_state_with_two_effects_of_the_same_key_cannot_be_assembled() -> void:
	assert_null(_hero_turn([], [], [P.TestPending.new(WATCH), P.TestPending.new(WATCH, PendingEffectExpiry.NEXT_OPPONENT_TURN_END)]))
	assert_push_error_count(1)


# ---- 期限 ----

func test_owner_next_turn_start_effect_stays_through_the_opponents_turn_and_goes_at_my_next_turn_start() -> void:
	var card := _card(10, P.PendingSourceEffect.new(WATCH, 0, func() -> PendingEffect: return P.TestPending.new(WATCH, PendingEffectExpiry.OWNER_NEXT_TURN_START)))
	var battle: Battle = _hero_turn([card], [ManaColor.RED])
	_play_red(battle, card)

	battle.end_turn([])
	assert_eq(battle.hero.pending_effects.size(), 1)
	battle.end_turn([])
	assert_true(battle.hero.pending_effects.is_empty())


func test_next_opponent_turn_end_effect_stays_at_my_turn_end_and_goes_at_the_opponents_turn_end() -> void:
	var card := _card(10, P.PendingSourceEffect.new(WATCH, 0, func() -> PendingEffect: return P.TestPending.new(WATCH, PendingEffectExpiry.NEXT_OPPONENT_TURN_END)))
	var battle: Battle = _hero_turn([card], [ManaColor.RED])
	_play_red(battle, card)

	battle.end_turn([])
	assert_eq(battle.hero.pending_effects.size(), 1)
	battle.end_turn([])
	assert_true(battle.hero.pending_effects.is_empty())


func test_owner_next_turn_end_effect_stays_at_the_turn_end_it_was_attached_and_goes_at_the_next_own_turn_end() -> void:
	var card := _card(10, P.PendingSourceEffect.new(WATCH, 0, func() -> PendingEffect: return P.TestPending.new(WATCH, PendingEffectExpiry.OWNER_NEXT_TURN_END)))
	var battle: Battle = _hero_turn([card], [ManaColor.RED])
	_play_red(battle, card)

	# 付けた自ターンの終了 → 相手ターンの終了（次の自ターン開始）では残る。
	battle.end_turn([])
	assert_eq(battle.hero.pending_effects.size(), 1)
	battle.end_turn([])
	assert_eq(battle.hero.pending_effects.size(), 1)
	# 次の自ターンの終了で消える。
	battle.end_turn([])
	assert_true(battle.hero.pending_effects.is_empty())


func test_owner_next_turn_end_effect_attached_in_the_opponents_turn_goes_at_the_immediately_following_own_turn_end() -> void:
	var card := _card(10, P.PendingSourceEffect.new(WATCH, 0, func() -> PendingEffect: return P.TestPending.new(WATCH, PendingEffectExpiry.OWNER_NEXT_TURN_END)))
	var hand_cards: Array[Playable] = S.hand()
	var enemy_hand: Array[Playable] = S.hand()
	enemy_hand.append(card)
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hand": hand_cards})
	builder.enemy = Builder.CombatantState.new({"hand": enemy_hand, "available": [ManaColor.RED]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()
	_play_red(battle, card)

	# 敵の自ターンに付けたものは、敵の次の自ターンの終了まで残る。英雄の自ターンの終了では消えない。
	battle.end_turn([])
	battle.end_turn([])
	assert_eq(battle.enemy.pending_effects.size(), 1)
	battle.end_turn([])
	assert_true(battle.enemy.pending_effects.is_empty())


func test_owner_next_turn_end_effect_present_from_the_start_goes_at_the_current_turns_end() -> void:
	var battle: Battle = _hero_turn([], [], [P.TestPending.new(WATCH, PendingEffectExpiry.OWNER_NEXT_TURN_END)])

	battle.end_turn([])

	assert_true(battle.hero.pending_effects.is_empty())


# ---- 値の修正と消費 ----

func test_multiplier_applies_to_the_base_and_truncates_then_addition_is_added() -> void:
	var battle: Battle = _hero_turn([], [ManaColor.RED], [P.AddingPending.new(WATCH, 3, false), P.MultiplyingPending.new(SECOND_STAGE, 125)])

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	# 付けた順によらず倍率が先：6×1.25＝7.5→7、＋3＝10（加算が先なら (6＋3)×1.25＝11）。
	assert_eq(battle.enemy.hp, S.HP - 10)


func test_several_multipliers_apply_one_by_one_in_attach_order_each_truncated() -> void:
	var battle: Battle = _hero_turn([], [ManaColor.BLUE], [P.MultiplyingPending.new(WATCH, 150), P.MultiplyingPending.new(SECOND_STAGE, 150)])

	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))

	# バリアにもかかる：6×1.5＝9、9×1.5＝13.5→13。
	assert_eq(battle.hero.barrier, 13)
	assert_eq(battle.hero.turn_record.barrier_gained, 13)


func test_addition_comes_after_the_base_and_before_barrier_absorption() -> void:
	var battle: Battle = _hero_turn([], [ManaColor.RED], [P.AddingPending.new(WATCH, 3, false)], Builder.CombatantState.new({"barrier": 2}))

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	# 6＋3＝9のうち2をバリアが吸収し、7がHPへ。
	assert_eq([battle.enemy.hp, battle.enemy.barrier], [S.HP - 7, 0])
	assert_true(battle.hero.turn_record.plays[0].body_damage[0].equals(DamageResult.new(2, 7, 0)))
	assert_eq(battle.hero.pending_effects.size(), 1)


func test_addition_also_applies_to_barrier_and_counts_in_the_history_total() -> void:
	var battle: Battle = _hero_turn([], [ManaColor.BLUE], [P.AddingPending.new(WATCH, 3, false)])

	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))

	assert_eq(battle.hero.barrier, 9)
	assert_eq(battle.hero.turn_record.barrier_gained, 9)


func test_an_effect_that_says_consume_is_removed_right_after_applying_its_modification() -> void:
	var battle: Battle = _hero_turn([], [ManaColor.RED, ManaColor.RED, ManaColor.RED], [P.AddingPending.new(WATCH, 3, true)])

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))
	assert_true(battle.hero.pending_effects.is_empty())
	battle.play(PlayRequest.new(S.red2_damage14.id, S.ids(battle, [ManaColor.RED, ManaColor.RED])))

	assert_eq(battle.enemy.hp, S.HP - 9 - 14)


func test_pending_effects_modify_only_the_owners_values_not_the_opponents() -> void:
	var hero_pending: Array[PendingEffect] = [P.AddingPending.new(WATCH, 3, true)]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"pending_effects": hero_pending})
	builder.enemy = Builder.CombatantState.new({"available": [ManaColor.RED]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.hero.hp, S.HP - 6)
	assert_eq(battle.hero.pending_effects.size(), 1)


func test_an_effect_attached_during_a_play_does_not_modify_that_plays_own_values() -> void:
	var effect := P.PendingSourceEffect.new(
		WATCH, 0,
		func() -> PendingEffect: return P.AddingPending.new(WATCH, 3, false),
		func(context: EffectContext) -> void: context.deal_damage(6, DamageOrigin.DIRECT, DamageMitigation.NORMAL))
	var card := _card(10, effect)
	var battle: Battle = _hero_turn([card], [ManaColor.RED, ManaColor.RED])

	_play_red(battle, card)
	assert_eq(battle.enemy.hp, S.HP - 6)
	# 次のカードからは修正する。
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.enemy.hp, S.HP - 6 - 9)


func test_a_consumed_by_play_effect_is_removed_after_the_owners_next_play_regardless_of_value_modification() -> void:
	var effect := P.PendingSourceEffect.new(WATCH, 0, func() -> PendingEffect: return P.ConsumedByPlayPending.new(WATCH))
	var card := _card(10, effect)
	var battle: Battle = _hero_turn([card], [ManaColor.RED, ManaColor.YELLOW, ManaColor.BLUE])

	# 付けた使用自身では消費しない。
	_play_red(battle, card)
	assert_eq(battle.hero.pending_effects.size(), 1)
	# 値を出さないカードでも消費する。
	battle.play(PlayRequest.new(S.yellow_any_no_effect.id, S.ids(battle, [ManaColor.YELLOW, ManaColor.BLUE])))

	assert_true(battle.hero.pending_effects.is_empty())


func test_a_consumed_by_play_effect_is_not_consumed_by_the_opponents_play() -> void:
	var hero_pending: Array[PendingEffect] = [P.ConsumedByPlayPending.new(WATCH)]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"pending_effects": hero_pending})
	builder.enemy = Builder.CombatantState.new({"available": [ManaColor.RED]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.hero.pending_effects.size(), 1)


# ---- 受けたダメージ ----

func test_taken_damage_reaches_the_receivers_pending_effects_with_context_and_result() -> void:
	var hero_log: Array = []
	var enemy_log: Array = []
	var hero_pending: Array[PendingEffect] = [P.DamageRecordingPending.new(WATCH, hero_log)]
	var enemy_pending: Array[PendingEffect] = [P.DamageRecordingPending.new(WATCH, enemy_log)]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"barrier": 2, "pending_effects": hero_pending})
	builder.enemy = Builder.CombatantState.new({"available": [ManaColor.RED], "pending_effects": enemy_pending})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(hero_log.size(), 1)
	var context: DamageContext = hero_log[0][0]
	assert_eq(context.source, Side.ENEMY)
	assert_same(context.source_playable, S.red1_damage6)
	assert_true(context.is_direct())
	assert_true(hero_log[0][1].equals(DamageResult.new(2, 4, 0)))
	assert_true(enemy_log.is_empty())


func test_damage_that_decided_the_battle_does_not_reach_pending_effects() -> void:
	var log: Array = []
	var hero_pending: Array[PendingEffect] = [P.DamageRecordingPending.new(WATCH, log)]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hp": 6, "pending_effects": hero_pending})
	builder.enemy = Builder.CombatantState.new({"available": [ManaColor.RED]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.winner, Side.ENEMY)
	assert_true(log.is_empty())


func test_the_damage_hook_can_consume_the_effect_and_attach_one_with_another_key() -> void:
	var hero_pending: Array[PendingEffect] = [P.DamageReactingPending.new(WATCH, func(context: PendingEffectContext) -> void:
		context.add_pending_effect(P.TestPending.new(SECOND_STAGE))
		context.consume())]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"pending_effects": hero_pending})
	builder.enemy = Builder.CombatantState.new({"available": [ManaColor.RED]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(_keys(battle.hero.pending_effects), [SECOND_STAGE])


func test_a_side_that_is_not_active_cannot_draw_extra() -> void:
	var hero_pending: Array[PendingEffect] = [P.DamageReactingPending.new(WATCH, func(context: PendingEffectContext) -> void: context.draw_mana())]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"pending_effects": hero_pending})
	builder.enemy = Builder.CombatantState.new({"available": [ManaColor.RED]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_push_error_count(1)
	assert_true(battle.hero.available_mana.is_empty())


# ---- 自ターン開始 ----

func test_turn_start_hook_runs_after_the_normal_draw_and_extra_draws_count_as_turn_draws() -> void:
	var count_at_hook: Array[int] = [-1]
	var random := S.ScriptedRandom.new()
	var hero_pending: Array[PendingEffect] = [P.TurnStartPending.new(WATCH, func(context: PendingEffectContext) -> void:
		count_at_hook[0] = random.calls
		context.draw_mana()
		context.consume())]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"pending_effects": hero_pending})
	builder.active_side = Side.ENEMY
	builder.random = random
	var battle: Battle = builder.build()

	battle.end_turn([])

	assert_eq(count_at_hook[0], S.DRAW_COUNT)
	assert_eq(random.calls, S.DRAW_COUNT + 1)
	assert_eq(battle.hero.available_mana.size(), S.DRAW_COUNT + 1)
	for mana in battle.hero.available_mana:
		assert_false(mana.is_carried)
	var distinct: Dictionary = {}
	for id in S.ids_of(battle.hero.available_mana):
		distinct[id] = true
	assert_eq(distinct.size(), S.DRAW_COUNT + 1)
	assert_true(battle.hero.pending_effects.is_empty())


func test_a_reattached_effect_with_the_same_key_and_value_is_not_removed_by_the_old_ones_expiry() -> void:
	var original := P.ReattachingPending.new(WATCH)
	var hero_pending: Array[PendingEffect] = [original]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"pending_effects": hero_pending})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()

	battle.end_turn([])

	# 失効するのは自ターン開始の時点で付いていた古い効果だけ。付け直した効果は値が等しくても別の効果として残る。
	assert_eq(battle.hero.pending_effects.size(), 1)
	var reattached: PendingEffect = battle.hero.pending_effects[0]
	assert_eq(reattached.key(), original.key())
	assert_not_same(reattached, original)


# ---- 決着後・解決後の操作 ----

func test_after_the_decision_extra_draws_and_pending_effect_additions_do_not_change_state() -> void:
	var attached: Array = [null]
	var card := _card(10, P.DecidingThenOperatingEffect.new(WATCH, func(context: EffectContext) -> void:
		context.deal_damage(S.HP, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
		context.draw_mana()
		attached[0] = context.add_pending_effect(P.TestPending.new(WATCH))
		context.gain_barrier(5)))
	var battle: Battle = _hero_turn([card], [ManaColor.RED])

	_play_red(battle, card)

	assert_eq(battle.winner, Side.HERO)
	assert_true(battle.hero.available_mana.is_empty())
	assert_false(attached[0])
	assert_true(battle.hero.pending_effects.is_empty())
	assert_eq(battle.hero.barrier, 0)


func test_using_a_kept_context_after_resolution_for_extra_draws_and_attachments_is_an_error() -> void:
	var kept: Array = [null]
	var card := _card(10, P.DecidingThenOperatingEffect.new(WATCH, func(context: EffectContext) -> void: kept[0] = context))
	var battle: Battle = _hero_turn([card], [ManaColor.RED])
	_play_red(battle, card)
	var before: String = S.snapshot(battle)
	assert_not_null(kept[0])

	kept[0].draw_mana()
	kept[0].add_pending_effect(P.TestPending.new(WATCH))

	assert_push_error_count(2)
	assert_eq(S.snapshot(battle), before)
	assert_true(battle.hero.pending_effects.is_empty())
