extends GutTest
## 3流派プール検証（M4-SIM-002）のカード効果：実装済みの力・護と、技の一部が SPEC の数値・キーワードどおりに発動する。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Support = preload("res://test/unit/content/cards/card_test_support.gd")

const R := ManaColor.RED
const B := ManaColor.BLUE
const Y := ManaColor.YELLOW


func _def(id: String) -> CardDefinition:
	for definition in SimulationPool.all_cards():
		if definition.id == id:
			return definition
	push_error("プールにないカード：%s" % id)
	return null


func _card(id: String, key: int = 1) -> CardInstance:
	return CardInstance.new(key, _def(id), false)


func _battle(hand: Array, available: Array, hero: Dictionary = {}, enemy: Dictionary = {}) -> Battle:
	return Support.versus(hand, available, hero, enemy)


func _play(battle: Battle, card: CardInstance, colors: Array) -> PlayOutcome:
	return battle.play(PlayRequest.new(card.key, S.ids(battle, colors)))


# --- 力 ---

func test_self_harm_strike_hurts_the_user_by_2_ignoring_barrier_and_the_enemy_by_6() -> void:
	var card := _card("sim_self_harm")
	var battle := _battle([card], [R], {"barrier": 5})

	assert_true(_play(battle, card, [R]).is_ok())

	assert_eq(battle.hero.hp, 38)
	assert_eq(battle.hero.barrier, 5)
	assert_eq(battle.enemy.hp, 34)


func test_pain_boost_is_4_and_8_once_the_hp_dropped_this_turn() -> void:
	var plain := _card("sim_pain_boost")
	var battle := _battle([plain], [R])
	_play(battle, plain, [R])
	assert_eq(battle.enemy.hp, 36)

	var self_harm := _card("sim_self_harm", 2)
	var boosted := _card("sim_pain_boost", 3)
	var after := _battle([self_harm, boosted], [R, R])
	_play(after, self_harm, [R])
	_play(after, boosted, [R])
	assert_eq(after.enemy.hp, 40 - 6 - 8)


func test_chain_blade_is_7_after_another_card_cut_the_enemy_hp() -> void:
	var hit := _card("sim_heavy_blow", 2)
	var chain := _card("sim_chain_blade", 3)
	var battle := _battle([hit, chain], [R, R, R])
	_play(battle, hit, [R, R])
	_play(battle, chain, [R])
	assert_eq(battle.enemy.hp, 40 - 12 - 7)


func test_chain_blade_is_4_without_a_previous_hit_and_when_the_previous_card_only_broke_barrier() -> void:
	var chain := _card("sim_chain_blade")
	var alone := _battle([chain], [R])
	_play(alone, chain, [R])
	assert_eq(alone.enemy.hp, 36)

	var hit := _card("sim_heavy_blow", 2)
	var second := _card("sim_chain_blade", 3)
	var barrier_only := _battle([hit, second], [R, R, R], {}, {"barrier": 20})
	_play(barrier_only, hit, [R, R])
	_play(barrier_only, second, [R])
	assert_eq(barrier_only.enemy.barrier, 20 - 12 - 4)
	assert_eq(barrier_only.enemy.hp, 40, "別のカードがHPを削っていないので4のまま")


func test_wall_breaker_adds_3_after_breaking_the_enemy_barrier_this_turn() -> void:
	var breaker := _card("sim_heavy_blow", 2)
	var wall := _card("sim_wall_breaker", 3)
	var battle := _battle([breaker, wall], [R, R, Y], {}, {"barrier": 5})
	_play(battle, breaker, [R, R])
	assert_eq(battle.enemy.barrier, 0)
	_play(battle, wall, [Y])
	assert_eq(battle.enemy.hp, 40 - 7 - 7)

	var alone := _battle([wall], [Y])
	_play(alone, wall, [Y])
	assert_eq(alone.enemy.hp, 36)


func test_absorb_strike_heals_half_of_the_hp_damage_rounded_down() -> void:
	var card := _card("sim_absorb_strike")
	var open := _battle([card], [R, B], {"hp": 30, "max_hp": 40})
	_play(open, card, [R, B])
	assert_eq(open.enemy.hp, 32)
	assert_eq(open.hero.hp, 34)

	var blocked := _battle([card], [R, B], {"hp": 30, "max_hp": 40}, {"barrier": 5})
	_play(blocked, card, [R, B])
	assert_eq(blocked.enemy.hp, 37, "HPに3")
	assert_eq(blocked.hero.hp, 31)


func test_absorb_heal_stops_at_the_maximum_hp() -> void:
	var card := _card("sim_absorb_strike")
	var battle := _battle([card], [R, B], {"hp": 39, "max_hp": 40})
	_play(battle, card, [R, B])
	assert_eq(battle.hero.hp, 40)


func test_crush_strike_destroys_an_enemy_bag_mana_only_when_it_breaks_the_barrier() -> void:
	var card := _card("sim_crush_strike")
	var broken := _battle([card], [Y, R], {}, {"barrier": 5})
	var before: int = broken.enemy.bag.remaining_count()
	_play(broken, card, [Y, R])
	assert_eq(broken.enemy.barrier, 0)
	assert_eq(broken.enemy.bag.remaining_count(), before - 1)
	assert_eq(broken.enemy.bag.refill_composition.size(), before - 1)

	var thick := _battle([card], [Y, R], {}, {"barrier": 30})
	_play(thick, card, [Y, R])
	assert_eq(thick.enemy.bag.remaining_count(), before)

	var none := _battle([card], [Y, R])
	_play(none, card, [Y, R])
	assert_eq(none.enemy.bag.remaining_count(), before, "割る対象のバリアがない")


func test_pierce_strike_ignores_barrier() -> void:
	var card := _card("sim_pierce_strike")
	var battle := _battle([card], [R, B], {}, {"barrier": 10})
	_play(battle, card, [R, B])
	assert_eq(battle.enemy.hp, 34)
	assert_eq(battle.enemy.barrier, 10)


func test_blood_price_can_pay_each_slot_with_two_life() -> void:
	var card := _card("sim_blood_price")
	var battle := _battle([card], [R])
	var request := PlayRequest.new(card.key, [S.ids(battle, [R])[0], SubstitutePayment.LIFE_ID] as Array[int])

	assert_true(battle.play(request).is_ok())

	assert_eq(battle.hero.hp, 38)
	assert_eq(battle.enemy.hp, 29)
	assert_eq(battle.hero.available_mana.size(), 0)


func test_thirst_strike_deals_16_for_one_red_at_hp_20_or_less() -> void:
	var card := _card("sim_thirst_strike")
	var battle := _battle([card], [R], {"hp": 20})
	assert_true(_play(battle, card, [R]).is_ok())
	assert_eq(battle.enemy.hp, 24)


func test_thirst_blood_heals_2_or_4_when_hp_was_lost_this_turn() -> void:
	var card := _card("sim_thirst_blood")
	var calm := _battle([card], [Y], {"hp": 30, "max_hp": 40})
	_play(calm, card, [Y])
	assert_eq(calm.hero.hp, 32)

	var harm := _card("sim_self_harm", 2)
	var hurt := _battle([harm, card], [R, Y], {"hp": 30, "max_hp": 40})
	_play(hurt, harm, [R])
	_play(hurt, card, [Y])
	assert_eq(hurt.hero.hp, 30 - 2 + 4)


func test_simulation_heavy_blow_is_12_while_the_main_one_stays_11() -> void:
	var card := _card("sim_heavy_blow")
	var battle := _battle([card], [R, R])
	_play(battle, card, [R, R])
	assert_eq(battle.enemy.hp, 28)
	assert_eq(CardCatalog.heavy_blow.id, "heavy_blow")
	assert_eq((CardCatalog.heavy_blow.effect as FixedEffect).damage.normal, 11)


# --- 護 ---

func test_intercept_gains_barrier_and_a_counter_of_the_same_amount() -> void:
	var card := _card("sim_intercept")
	var battle := _battle([card], [B])
	_play(battle, card, [B])
	assert_eq(battle.hero.barrier, 3)
	assert_eq(battle.hero.counter, 3)

	var heavy := _card("sim_heavy_intercept")
	var other := _battle([heavy], [B, R])
	_play(other, heavy, [B, R])
	assert_eq(other.hero.barrier, 6)
	assert_eq(other.hero.counter, 6)


func test_stance_thrust_is_3_and_6_after_gaining_barrier_this_turn() -> void:
	var thrust := _card("sim_stance_thrust")
	var plain := _battle([thrust], [R])
	_play(plain, thrust, [R])
	assert_eq(plain.enemy.hp, 37)

	var ward := _card("sim_great_ward", 2)
	var guarded := _battle([ward, thrust], [B, R, R])
	_play(guarded, ward, [B, R])
	_play(guarded, thrust, [R])
	assert_eq(guarded.hero.barrier, 8)
	assert_eq(guarded.enemy.hp, 34)


func test_shield_bash_adds_half_the_current_barrier_and_can_pay_with_barrier() -> void:
	var card := _card("sim_shield_bash")
	var battle := _battle([card], [B, R], {"barrier": 7})
	_play(battle, card, [B, R])
	assert_eq(battle.enemy.hp, 40 - 9)
	assert_eq(battle.hero.barrier, 7, "バリアは消費しない")

	var paying := _battle([card], [B], {"barrier": 8})
	var request := PlayRequest.new(card.key, [S.ids(paying, [B])[0], SubstitutePayment.BARRIER_ID] as Array[int])
	assert_true(paying.play(request).is_ok())
	assert_eq(paying.hero.barrier, 6)
	assert_eq(paying.enemy.hp, 40 - 6 - 3, "代償を払った後の現在のバリア6の半分")


func test_ward_double_doubles_the_barrier_and_is_exhausted() -> void:
	var card := _card("sim_ward_double")
	var battle := _battle([card], [Y], {"barrier": 5})
	_play(battle, card, [Y])
	assert_eq(battle.hero.barrier, 10)
	assert_true(card.effect.exhausts_on_use())


func test_guard_strike_deals_damage_equal_to_the_barrier_it_gained() -> void:
	var card := _card("sim_guard_strike")
	var battle := _battle([card], [B], {"barrier": 4})
	_play(battle, card, [B])
	assert_eq(battle.hero.barrier, 7)
	assert_eq(battle.enemy.hp, 37, "既存のバリアではなく、得た3")


func test_ward_cannon_is_8_and_can_pay_both_slots_with_four_barrier() -> void:
	var card := _card("sim_ward_cannon")
	var battle := _battle([card], [], {"barrier": 5})
	var both := [SubstitutePayment.BARRIER_ID, SubstitutePayment.BARRIER_ID] as Array[int]
	assert_true(battle.play(PlayRequest.new(card.key, both)).is_ok())
	assert_eq(battle.hero.barrier, 1)
	assert_eq(battle.enemy.hp, 32)


func test_draw_ward_gains_barrier_and_draws_one_extra_mana() -> void:
	var card := _card("sim_draw_ward")
	var battle := _battle([card], [Y])
	_play(battle, card, [Y])
	assert_eq(battle.hero.barrier, 3)
	assert_eq(battle.hero.available_mana.size(), 1)


func test_barrier_spend_strike_spends_2_for_5_damage_and_chains_an_extra_draw() -> void:
	var card := _card("sim_barrier_spend")
	var battle := _battle([card], [B], {"barrier": 5})
	_play(battle, card, [B])
	assert_eq(battle.hero.barrier, 3)
	assert_eq(battle.enemy.hp, 35)
	assert_eq(battle.hero.available_mana.size(), 1)


func test_barrier_spend_strike_is_unusable_with_barrier_1_or_less() -> void:
	var card := _card("sim_barrier_spend")
	var one := _battle([card], [B], {"barrier": 1})
	assert_false(one.can_play(PlayRequest.new(card.key, S.ids(one, [B]))))
	var two := _battle([card], [B], {"barrier": 2})
	assert_true(two.can_play(PlayRequest.new(card.key, S.ids(two, [B]))))


func test_mirror_realm_and_guardian_oath_use_the_simulation_costs() -> void:
	assert_eq(_def("sim_mirror_realm").cost, [CostSlot.BLUE, CostSlot.ANY])
	assert_eq(_def("sim_guardian_oath").cost, [CostSlot.YELLOW])
	assert_eq(CardCatalog.mirror_realm.cost, [CostSlot.BLUE, CostSlot.BLUE], "本編は変えない")
	assert_eq(CardCatalog.guardian_oath.cost, [CostSlot.BLUE], "本編は変えない")

	var oath := _card("sim_guardian_oath")
	var other := _card("sim_great_ward", 2)
	var battle := _battle([oath, other], [Y, B, R])
	_play(battle, oath, [Y])
	_play(battle, other, [B, R])
	assert_eq(battle.hero.barrier, 3 + 8 + 2)


# --- 技 ---

func test_color_change_strike_can_be_paid_with_any_two_colors() -> void:
	var card := _card("sim_color_change")
	var battle := _battle([card], [B, Y])
	assert_true(_play(battle, card, [B, Y]).is_ok())
	assert_eq(battle.enemy.hp, 33)


func test_bombard_turns_an_enemy_bag_mana_into_an_8_damage_bomb() -> void:
	var card := _card("sim_bombard")
	var battle := _battle([card], [Y, R])
	assert_true(_play(battle, card, [Y, R]).is_ok())
	var bombs: Array[int] = battle.enemy.bag.tokens().filter(func(t: int) -> bool: return BagToken.is_bomb(t))
	assert_eq(bombs.size(), 1)
	assert_true(BagToken.is_strong_bomb(bombs[0]))
	assert_eq(BagToken.STRONG_BOMB_DAMAGE, 8)


func test_reorganize_costs_one_any_mana_in_the_simulation_only() -> void:
	assert_eq(_def("sim_reorganize").cost, [CostSlot.ANY])
	assert_eq(CardCatalog.reorganize.cost, [CostSlot.YELLOW])
	assert_true(_def("sim_reorganize").effect.is_candidate_effect())


func test_branch_art_is_the_main_definition_and_matches_the_simulation_table() -> void:
	var card := _card("branch_art")
	assert_eq(card.cost, [CostSlot.YELLOW, CostSlot.ANY])
	var red := _battle([card], [Y, R])
	_play(red, card, [Y, R])
	assert_eq(red.enemy.hp, 32)
	var blue := _battle([card], [Y, B])
	_play(blue, card, [Y, B])
	assert_eq(blue.hero.barrier, 7)
	var yellow := _battle([card], [Y, Y])
	_play(yellow, card, [Y, Y])
	assert_eq(yellow.enemy.hp, 36)
	assert_eq(yellow.hero.barrier, 3)


# --- 未実装（第2段階） ---

func test_unimplemented_cards_are_flagged_and_resolve_only_the_numeric_part() -> void:
	var card := _card("sim_reverse")
	assert_false(SimulationPool.is_implemented(card.definition))
	assert_string_contains(PlayableText.describe(card), "【未実装】")

	var battle := _battle([card], [Y])
	assert_true(_play(battle, card, [Y]).is_ok())
	assert_eq(battle.hero.barrier, 2)


func test_implemented_cards_have_no_unimplemented_mark() -> void:
	assert_false(PlayableText.describe(_card("sim_intercept")).contains("未実装"))
	assert_false(PlayableText.describe(_card("branch_art")).contains("未実装"))


func test_card_face_is_the_short_spec_text_and_the_detail_adds_the_keyword_definitions() -> void:
	var intercept := _card("sim_intercept")
	assert_eq(PlayableText.describe(intercept), "バリア3、反撃")
	assert_string_contains(PlayableText.describe(intercept, true), "反撃＝得たバリア分の反撃値を得て")

	var bash := _card("sim_shield_bash")
	assert_string_contains(PlayableText.describe(bash, true), "結界代償＝マナの代わりにバリア2で1マナ分を払える")
	var blood := _card("sim_blood_price")
	assert_string_contains(PlayableText.describe(blood, true), "ライフ代替＝1マナを2ライフで払える")
	var thirst := _card("sim_thirst_strike")
	assert_string_contains(PlayableText.describe(thirst, true), "HP20以下でコスト−2")


func test_unimplemented_face_is_short_and_the_detail_says_what_is_missing() -> void:
	var card := _card("sim_replay")
	assert_eq(PlayableText.describe(card), "【未実装】使用済みを全て使用した順の逆順でデッキトップへ、使い切り")
	assert_string_contains(PlayableText.describe(card, true), "未実装の部分：再演")
	assert_string_contains(PlayableText.describe(card, true), "実装済みの数値部分だけ解決する")


func test_creating_an_effect_with_an_unknown_item_or_inconsistent_flags_is_rejected() -> void:
	assert_null(SimCardEffect.create("x", {"no_such_item": 1}))
	assert_null(SimCardEffect.create("x", {"implemented": false}))
	assert_push_error_count(2)
