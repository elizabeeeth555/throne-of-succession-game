extends GutTest
## M4-SIM-002 のために足した戦闘の土台の規則：バリア・反撃値の半減、反撃値、ターン内の履歴、代償の支払い、コストの差し替え、袋の破壊。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


func _effect_card(id: int, cost: Array[int], effect: CardEffect) -> CardInstance:
	return CardInstance.new(id, CardDefinition.create("test_sim_%d" % id, "テスト%d" % id, CardKind.ATTACK, CardStyle.COMMON, cost, effect), false)


# --- 半減 ---

func _battle_with(hero_state: Dictionary, enemy_state: Dictionary = {}) -> Battle:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new(hero_state)
	builder.enemy = Builder.CombatantState.new(enemy_state)
	builder.random = S.ScriptedRandom.new()
	return builder.build()


func test_barrier_and_counter_halve_rounding_up_at_the_next_own_turn_start() -> void:
	var battle := _battle_with({"barrier": 7, "counter": 5, "halves_barrier": true})

	battle.end_turn([])
	assert_eq(battle.hero.barrier, 7, "敵ターン中は残る")
	battle.end_turn([])

	assert_eq(battle.hero.barrier, 4)
	assert_eq(battle.hero.counter, 3)


func test_a_combatant_that_does_not_halve_loses_the_barrier_as_before() -> void:
	var battle := _battle_with({"barrier": 7, "counter": 0})

	S.pass_round(battle)

	assert_eq(battle.hero.barrier, 0)


func test_barrier_extend_prevents_the_next_halving_for_barrier_and_counter() -> void:
	var battle := _battle_with({"barrier": 7, "counter": 5, "halves_barrier": true, "pending_effects": [BarrierCarryPending.new()]})

	S.pass_round(battle)

	assert_eq(battle.hero.barrier, 7)
	assert_eq(battle.hero.counter, 5)
	S.pass_round(battle)
	assert_eq(battle.hero.barrier, 4, "防げるのは次の1回だけ")


# --- 反撃値 ---

func _enemy_attack_card(damage: int) -> CardInstance:
	return _effect_card(900, [CostSlot.RED], S.ActionEffect.new(func(context: EffectContext) -> void:
		context.deal_damage(damage, DamageOrigin.DIRECT, DamageMitigation.NORMAL)))


func _counter_battle(barrier: int, counter: int, damage: int) -> Battle:
	var attack := _enemy_attack_card(damage)
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"barrier": barrier, "counter": counter, "available": [] as Array[int]})
	builder.enemy = Builder.CombatantState.new({"hand": [attack], "available": [ManaColor.RED], "hp": 40})
	builder.active_side = Side.ENEMY
	builder.random = S.ScriptedRandom.new()
	return builder.build()


func test_a_direct_attack_absorbed_by_barrier_is_returned_up_to_the_counter_and_reduces_it() -> void:
	var battle := _counter_battle(6, 4, 5)
	var attack: Playable = battle.enemy.playables[0]

	assert_true(battle.play(PlayRequest.new(attack.key, S.ids(battle, [ManaColor.RED]))).is_ok())

	assert_eq(battle.hero.barrier, 1)
	assert_eq(battle.hero.counter, 0, "吸収5のうち反撃値4まで返す")
	assert_eq(battle.enemy.hp, 36)


func test_barrier_damage_is_returned_in_full_when_the_counter_is_large_and_the_enemy_barrier_is_ignored() -> void:
	var battle := _counter_battle(6, 10, 4)
	battle.enemy.gain_barrier(20)
	var attack: Playable = battle.enemy.playables[0]

	battle.play(PlayRequest.new(attack.key, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.hero.counter, 6)
	assert_eq(battle.enemy.hp, 36)
	assert_eq(battle.enemy.barrier, 20)


func test_damage_through_the_barrier_into_hp_is_not_returned() -> void:
	var battle := _counter_battle(0, 5, 4)
	var attack: Playable = battle.enemy.playables[0]

	battle.play(PlayRequest.new(attack.key, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.hero.hp, 36)
	assert_eq(battle.hero.counter, 5)
	assert_eq(battle.enemy.hp, 40)


func test_the_returned_damage_does_not_trigger_another_counter() -> void:
	var battle := _counter_battle(6, 4, 5)
	battle.enemy.counter = 9
	var attack: Playable = battle.enemy.playables[0]

	battle.play(PlayRequest.new(attack.key, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.enemy.counter, 9)


# --- ターン内の履歴 ---

func test_hp_lost_and_enemy_barrier_broken_are_recorded_in_the_turn_record() -> void:
	var hit := _effect_card(901, [CostSlot.RED], S.ActionEffect.new(func(context: EffectContext) -> void:
		context.deal_damage(8, DamageOrigin.DIRECT, DamageMitigation.NORMAL)))
	var self_hit := _effect_card(902, [CostSlot.RED], S.ActionEffect.new(func(context: EffectContext) -> void:
		context.lose_own_hp(3)))
	var battle := _battle_with({"hand": [hit, self_hit], "available": [ManaColor.RED, ManaColor.RED]}, {"barrier": 5})

	battle.play(PlayRequest.new(hit.key, S.ids(battle, [ManaColor.RED])))
	assert_true(battle.hero.turn_record.enemy_barrier_broken)
	assert_eq(battle.hero.turn_record.hp_lost, 0)
	battle.play(PlayRequest.new(self_hit.key, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.hero.turn_record.hp_lost, 3)
	assert_eq(battle.hero.hp, 37)
	assert_eq(battle.hero.barrier, 0)
	S.pass_round(battle)
	assert_eq(battle.hero.turn_record.hp_lost, 0, "次の自ターン開始で消える")
	assert_false(battle.hero.turn_record.enemy_barrier_broken)


func test_damage_that_leaves_barrier_does_not_count_as_breaking_it() -> void:
	var hit := _effect_card(901, [CostSlot.RED], S.ActionEffect.new(func(context: EffectContext) -> void:
		context.deal_damage(3, DamageOrigin.DIRECT, DamageMitigation.NORMAL)))
	var battle := _battle_with({"hand": [hit], "available": [ManaColor.RED]}, {"barrier": 5})

	battle.play(PlayRequest.new(hit.key, S.ids(battle, [ManaColor.RED])))

	assert_false(battle.hero.turn_record.enemy_barrier_broken)


# --- 代償の支払い ---

class SubstituteEffect extends CardEffect:
	var kind: int

	func _init(p_kind: int) -> void:
		kind = p_kind

	func substitute_payment() -> int:
		return kind

	func resolve(_usage: Usage, context: EffectContext) -> void:
		context.deal_damage(1, DamageOrigin.DIRECT, DamageMitigation.NORMAL)


func _substitute_battle(kind: int, hero_state: Dictionary) -> Dictionary:
	var card := _effect_card(910, [CostSlot.BLUE, CostSlot.ANY], SubstituteEffect.new(kind))
	var state := {"hand": [card], "available": [ManaColor.BLUE, ManaColor.RED]}
	state.merge(hero_state, true)
	return {"battle": _battle_with(state), "card": card}


func test_a_barrier_substitute_pays_a_slot_with_two_barrier_instead_of_mana() -> void:
	var built := _substitute_battle(SubstitutePayment.BARRIER, {"barrier": 5})
	var battle: Battle = built["battle"]
	var card: CardInstance = built["card"]
	var blue: Array[int] = S.ids(battle, [ManaColor.BLUE])
	var request := PlayRequest.new(card.key, [blue[0], SubstitutePayment.BARRIER_ID] as Array[int])

	assert_true(battle.can_play(request))
	assert_true(battle.play(request).is_ok())

	assert_eq(battle.hero.barrier, 3)
	assert_eq(battle.hero.available_mana.size(), 1, "任意枠は赤を使わない")
	assert_eq(battle.hero.available_mana[0].color, ManaColor.RED)


func test_a_barrier_substitute_needs_enough_barrier_and_the_matching_kind() -> void:
	var built := _substitute_battle(SubstitutePayment.BARRIER, {"barrier": 1})
	var battle: Battle = built["battle"]
	var card: CardInstance = built["card"]
	var blue: Array[int] = S.ids(battle, [ManaColor.BLUE])

	assert_false(battle.can_play(PlayRequest.new(card.key, [blue[0], SubstitutePayment.BARRIER_ID] as Array[int])), "バリア不足")
	assert_false(battle.can_play(PlayRequest.new(card.key, [blue[0], SubstitutePayment.LIFE_ID] as Array[int])), "方式が違う")


func test_a_life_substitute_loses_two_hp_per_slot_and_records_the_loss_but_cannot_kill() -> void:
	var built := _substitute_battle(SubstitutePayment.LIFE, {"hp": 10})
	var battle: Battle = built["battle"]
	var card: CardInstance = built["card"]
	var both := [SubstitutePayment.LIFE_ID, SubstitutePayment.LIFE_ID] as Array[int]

	assert_true(battle.play(PlayRequest.new(card.key, both)).is_ok())
	assert_eq(battle.hero.hp, 6)
	assert_eq(battle.hero.turn_record.hp_lost, 4)

	var low := _substitute_battle(SubstitutePayment.LIFE, {"hp": 4})
	assert_false((low["battle"] as Battle).can_play(PlayRequest.new((low["card"] as CardInstance).key, both)), "払うとHPが0になる")


func test_a_card_without_substitute_rejects_the_marker() -> void:
	var built := _substitute_battle(SubstitutePayment.NONE, {"barrier": 9})
	var battle: Battle = built["battle"]
	var card: CardInstance = built["card"]
	var blue: Array[int] = S.ids(battle, [ManaColor.BLUE])

	assert_false(battle.can_play(PlayRequest.new(card.key, [blue[0], SubstitutePayment.BARRIER_ID] as Array[int])))


func test_payment_options_list_substitute_variants_only_for_cards_that_allow_them() -> void:
	var built := _substitute_battle(SubstitutePayment.BARRIER, {"barrier": 5})
	var options := PaymentOptions.options_for(built["battle"], (built["card"] as CardInstance).key)
	var substituted: Array = options.filter(func(o: PaymentOption) -> bool: return o.payment.any(func(id: int) -> bool: return id < 0))

	assert_gt(options.size(), substituted.size())
	assert_false(substituted.is_empty())
	for option: PaymentOption in substituted:
		assert_true(option.kinds.any(func(k: ManaKind) -> bool: return k.substitute == SubstitutePayment.BARRIER))

	var plain := _substitute_battle(SubstitutePayment.NONE, {"barrier": 5})
	for option in PaymentOptions.options_for(plain["battle"], (plain["card"] as CardInstance).key):
		assert_false(option.payment.any(func(id: int) -> bool: return id < 0))


func test_without_enough_barrier_no_substitute_option_is_listed() -> void:
	var built := _substitute_battle(SubstitutePayment.BARRIER, {"barrier": 0})
	for option in PaymentOptions.options_for(built["battle"], (built["card"] as CardInstance).key):
		assert_false(option.payment.any(func(id: int) -> bool: return id < 0))


# --- コストの差し替え ---

func test_thirst_strike_cost_drops_two_slots_from_the_right_at_hp_20_or_less() -> void:
	var card := CardInstance.new(920, SimulationPool.power_cards.filter(func(d: CardDefinition) -> bool: return d.id == "sim_thirst_strike")[0], false)
	var healthy := _battle_with({"hand": [card], "available": [ManaColor.RED, ManaColor.RED, ManaColor.RED], "hp": 21})
	var hurt := _battle_with({"hand": [card], "available": [ManaColor.RED, ManaColor.RED, ManaColor.RED], "hp": 20})

	assert_eq(card.current_cost(healthy.hero), [CostSlot.RED, CostSlot.RED, CostSlot.RED])
	assert_eq(card.current_cost(hurt.hero), [CostSlot.RED])
	assert_false(healthy.can_play(PlayRequest.new(card.key, S.ids(healthy, [ManaColor.RED]))))
	assert_true(hurt.can_play(PlayRequest.new(card.key, S.ids(hurt, [ManaColor.RED]))))
	assert_eq(PaymentOptions.options_for(hurt, card.key).size(), 1)
	assert_eq(PaymentOptions.options_for(hurt, card.key)[0].payment.size(), 1)


# --- 袋の破壊 ---

func test_destroying_a_bag_mana_removes_it_from_the_contents_and_the_refill_composition() -> void:
	var bag := ManaBag.create([ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW, ManaColor.YELLOW] as Array[int])

	var token := bag.destroy_random(S.ScriptedRandom.new([2]))

	assert_eq(token, ManaColor.BLUE)
	assert_eq(bag.remaining_count(), 4)
	assert_eq(bag.refill_composition.size(), 4)
	assert_eq(bag.composition_count_of(ManaColor.BLUE), 0)


func test_destroying_is_refused_when_the_composition_would_not_cover_the_draws() -> void:
	var bag := ManaBag.create_ordered([ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW] as Array[int], 3, [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW] as Array[int])

	assert_eq(bag.destroy_random(S.ScriptedRandom.new()), -1)
	assert_eq(bag.remaining_count(), 3)
