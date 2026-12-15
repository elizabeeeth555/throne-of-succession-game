extends GutTest
## 刻印の条件11種（M4-INS-001。初回試遊値）。効果は見ず、各自ターンの記録（発動済みか）で判定を確かめる。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")
const I = preload("res://test/unit/content/inscriptions/inscription_test_support.gd")

const RED := ManaColor.RED
const BLUE := ManaColor.BLUE
const YELLOW := ManaColor.YELLOW


func _slash(id: int = 1) -> CardInstance:
	return C.instance(id, CardCatalog.slash)


func _attack2(id: int = 2) -> CardInstance:
	return C.instance(id, CardCatalog.basic_attack)


func _defense(id: int = 3) -> CardInstance:
	return C.instance(id, CardCatalog.basic_defense)


func _support(id: int = 4) -> CardInstance:
	return C.instance(id, CardCatalog.basic_support)


# ---- 転調 ----

func test_modulation_fires_when_two_consecutive_cards_have_disjoint_payment_colors() -> void:
	var slash := _slash()
	var defense := _defense()
	var battle: Battle = I.versus(InscriptionCatalog.MODULATION, InscriptionCatalog.PURSUIT, [slash, defense], [RED, BLUE])

	C.play(battle, slash, [RED])
	assert_false(I.fired(battle), "1枚目では判定する相手がない")
	C.play(battle, defense, [BLUE])

	assert_true(I.fired(battle))


func test_modulation_does_not_fire_when_the_consecutive_cards_share_a_payment_color() -> void:
	var slash := _slash()
	var attack := _attack2()
	var battle: Battle = I.versus(InscriptionCatalog.MODULATION, InscriptionCatalog.PURSUIT, [slash, attack], [RED, RED])

	C.play(battle, slash, [RED])
	C.play(battle, attack, [RED])

	assert_false(I.fired(battle))


func test_modulation_compares_only_the_last_two_cards() -> void:
	var slash := _slash()
	var attack := _attack2()
	var defense := _defense()
	var battle: Battle = I.versus(InscriptionCatalog.MODULATION, InscriptionCatalog.PURSUIT, [slash, attack, defense], [RED, RED, BLUE])

	C.play(battle, slash, [RED])
	C.play(battle, attack, [RED])
	assert_false(I.fired(battle))
	C.play(battle, defense, [BLUE])

	assert_true(I.fired(battle))


func test_modulation_judges_by_the_color_actually_paid_so_a_white_mana_counts_as_its_specified_color() -> void:
	var slash := _slash()
	var defense := _defense()
	# 白で青を払う：直前の赤とは重ならない。白で赤を払うなら重なる。
	var battle: Battle = I.versus(InscriptionCatalog.MODULATION, InscriptionCatalog.PURSUIT, [slash, defense], [RED, ManaColor.WHITE])
	C.play(battle, slash, [RED])
	var white_id: int = I.nth(battle, ManaColor.WHITE)
	I.play_ids(battle, defense, [white_id] as Array[int], [BLUE] as Array[int])
	assert_true(I.fired(battle))

	var other: Battle = I.versus(InscriptionCatalog.MODULATION, InscriptionCatalog.PURSUIT, [slash, _attack2()], [RED, ManaColor.WHITE])
	C.play(other, slash, [RED])
	I.play_ids(other, _attack2(), [I.nth(other, ManaColor.WHITE)] as Array[int], [RED] as Array[int])
	assert_false(I.fired(other))


# ---- 攻守 ----

func test_attack_defense_needs_both_an_attack_card_and_a_defense_card_in_the_same_turn() -> void:
	var slash := _slash()
	var attack := _attack2()
	var defense := _defense()
	var battle: Battle = I.versus(InscriptionCatalog.ATTACK_DEFENSE, InscriptionCatalog.PURSUIT, [slash, attack, defense], [RED, RED, BLUE])

	C.play(battle, slash, [RED])
	C.play(battle, attack, [RED])
	assert_false(I.fired(battle), "攻撃だけでは満たさない")
	C.play(battle, defense, [BLUE])

	assert_true(I.fired(battle))


func test_attack_defense_does_not_count_a_support_card() -> void:
	var slash := _slash()
	var support := _support()
	var battle: Battle = I.versus(InscriptionCatalog.ATTACK_DEFENSE, InscriptionCatalog.PURSUIT, [slash, support], [RED, YELLOW])

	C.play(battle, slash, [RED])
	C.play(battle, support, [YELLOW])

	assert_false(I.fired(battle))


# ---- 布石・蓄力（プール由来） ----

func test_groundwork_fires_when_one_pool_mana_is_paid_but_not_for_drawn_mana() -> void:
	var slash := _slash()
	var drawn_only: Battle = I.versus(InscriptionCatalog.GROUNDWORK, InscriptionCatalog.PURSUIT, [slash], [RED])
	C.play(drawn_only, slash, [RED])
	assert_false(I.fired(drawn_only))

	var with_pool: Battle = I.versus(InscriptionCatalog.GROUNDWORK, InscriptionCatalog.PURSUIT, [slash], [], {"carried": [RED]})
	C.play(with_pool, slash, [RED])
	assert_true(I.fired(with_pool))


func test_charge_needs_two_pool_manas_paid_possibly_across_cards() -> void:
	var slash := _slash()
	var attack := _attack2()
	var one: Battle = I.versus(InscriptionCatalog.CHARGE, InscriptionCatalog.PURSUIT, [slash, attack], [RED], {"carried": [RED]})
	C.play(one, slash, [RED])
	C.play(one, attack, [RED])
	assert_false(I.fired(one), "プール由来1個と当ターン抽選1個")

	var two: Battle = I.versus(InscriptionCatalog.CHARGE, InscriptionCatalog.PURSUIT, [slash, attack], [], {"carried": [RED, RED]})
	C.play(two, slash, [RED])
	assert_false(I.fired(two))
	C.play(two, attack, [RED])
	assert_true(I.fired(two))


func test_a_returned_pool_mana_paid_again_is_another_payment_event() -> void:
	# 点火で返却した持ち越しの赤を、もう一度払うと2回目の支払い（プール由来2個）として数える。
	var ignite := C.instance(5, CardCatalog.ignite)
	var slash := _slash()
	var attack := _attack2()
	var battle: Battle = I.versus(InscriptionCatalog.CHARGE, InscriptionCatalog.PURSUIT, [ignite, slash, attack], [YELLOW], {"carried": [RED]})
	C.play(battle, ignite, [YELLOW])
	var red: int = I.nth(battle, RED)
	I.play_ids(battle, slash, [red] as Array[int], [] as Array[int], {"ignite": red})
	assert_false(I.fired(battle))

	I.play_ids(battle, attack, [red] as Array[int])

	assert_true(I.fired(battle))


# ---- 同調 ----

func test_attunement_fires_when_the_chosen_color_is_paid_in_two_different_payment_events() -> void:
	var slash := _slash()
	var attack := _attack2()
	var battle: Battle = I.versus(InscriptionCatalog.ATTUNEMENT, InscriptionCatalog.PURSUIT, [slash, attack], [RED, RED], {}, {}, RED)
	C.play(battle, slash, [RED])
	assert_false(I.fired(battle))

	C.play(battle, attack, [RED])

	assert_true(I.fired(battle))


func test_attunement_counts_two_payments_of_the_color_inside_one_card() -> void:
	var heavy := C.instance(6, CardCatalog.heavy_blow)
	var battle: Battle = I.versus(InscriptionCatalog.ATTUNEMENT, InscriptionCatalog.PURSUIT, [heavy], [RED, RED], {}, {}, RED)

	C.play(battle, heavy, [RED, RED])

	assert_true(I.fired(battle))


func test_attunement_ignores_other_colors_and_counts_a_white_paid_as_the_chosen_color() -> void:
	var slash := _slash()
	var attack := _attack2()
	var defense := _defense()
	var other: Battle = I.versus(InscriptionCatalog.ATTUNEMENT, InscriptionCatalog.PURSUIT, [slash, defense], [RED, BLUE], {}, {}, RED)
	C.play(other, slash, [RED])
	C.play(other, defense, [BLUE])
	assert_false(I.fired(other))

	var white: Battle = I.versus(InscriptionCatalog.ATTUNEMENT, InscriptionCatalog.PURSUIT, [slash, attack], [RED, ManaColor.WHITE], {}, {}, RED)
	C.play(white, slash, [RED])
	I.play_ids(white, attack, [I.nth(white, ManaColor.WHITE)] as Array[int], [RED] as Array[int])
	assert_true(I.fired(white))


func test_a_returned_mana_paid_again_counts_as_another_attunement_event() -> void:
	var ignite := C.instance(5, CardCatalog.ignite)
	var slash := _slash()
	var attack := _attack2()
	var battle: Battle = I.versus(InscriptionCatalog.ATTUNEMENT, InscriptionCatalog.PURSUIT, [ignite, slash, attack], [YELLOW, RED], {}, {}, RED)
	C.play(battle, ignite, [YELLOW])
	var red: int = I.nth(battle, RED)
	I.play_ids(battle, slash, [red] as Array[int], [] as Array[int], {"ignite": red})
	assert_false(I.fired(battle))

	I.play_ids(battle, attack, [red] as Array[int])

	assert_true(I.fired(battle))


# ---- 連奏 ----

func test_ensemble_fires_on_the_third_card_of_the_turn() -> void:
	var slash := _slash()
	var attack := _attack2()
	var defense := _defense()
	var battle: Battle = I.versus(InscriptionCatalog.ENSEMBLE, InscriptionCatalog.PURSUIT, [slash, attack, defense], [RED, RED, BLUE])

	C.play(battle, slash, [RED])
	C.play(battle, attack, [RED])
	assert_false(I.fired(battle))
	C.play(battle, defense, [BLUE])

	assert_true(I.fired(battle))


# ---- 出し切り ----

func test_exhaust_needs_three_drawn_manas_paid_and_pool_manas_do_not_count() -> void:
	var slash := _slash()
	var attack := _attack2()
	var defense := _defense()
	var pool_mixed: Battle = I.versus(InscriptionCatalog.EXHAUST, InscriptionCatalog.PURSUIT, [slash, attack, defense], [RED, BLUE], {"carried": [RED]})
	C.play(pool_mixed, slash, [RED])
	C.play(pool_mixed, attack, [RED])
	C.play(pool_mixed, defense, [BLUE])
	assert_false(I.fired(pool_mixed), "当ターン抽選は2個だけ")

	var drawn: Battle = I.versus(InscriptionCatalog.EXHAUST, InscriptionCatalog.PURSUIT, [slash, attack, defense], [RED, RED, BLUE])
	C.play(drawn, slash, [RED])
	C.play(drawn, attack, [RED])
	assert_false(I.fired(drawn))
	C.play(drawn, defense, [BLUE])
	assert_true(I.fired(drawn))


func test_exhaust_counts_a_mana_drawn_by_an_additional_draw_this_turn() -> void:
	var slash := _slash()
	var attack := _attack2()
	var third_card := _slash(7)
	var without: Battle = I.versus(InscriptionCatalog.EXHAUST, InscriptionCatalog.PURSUIT, [slash, attack, third_card], [RED, RED])
	C.play(without, slash, [RED])
	C.play(without, attack, [RED])
	assert_false(I.fired(without))

	# 追加抽選（袋から1個。乱数0なら袋の先頭の赤）も当ターン抽選として数える。
	var with_extra: Battle = I.versus(InscriptionCatalog.EXHAUST, InscriptionCatalog.PURSUIT, [slash, attack, third_card], [RED, RED])
	with_extra.draw_mana(Side.HERO)
	C.play(with_extra, slash, [RED])
	C.play(with_extra, attack, [RED])
	assert_false(I.fired(with_extra))
	C.play(with_extra, third_card, [RED])
	assert_true(I.fired(with_extra))


# ---- 連斬 ----

func test_chain_slash_needs_two_differently_named_attack_cards_that_each_reduce_hp_or_barrier() -> void:
	var slash := _slash()
	var attack := _attack2()
	var battle: Battle = I.versus(InscriptionCatalog.CHAIN_SLASH, InscriptionCatalog.PURSUIT, [slash, attack], [RED, RED])
	C.play(battle, slash, [RED])
	assert_false(I.fired(battle))

	C.play(battle, attack, [RED])

	assert_true(I.fired(battle))


func test_chain_slash_counts_a_hit_that_only_reduces_the_enemy_barrier() -> void:
	var slash := _slash()
	var attack := _attack2()
	var battle: Battle = I.versus(InscriptionCatalog.CHAIN_SLASH, InscriptionCatalog.PURSUIT, [slash, attack], [RED, RED], {}, {"barrier": 30})

	C.play(battle, slash, [RED])
	C.play(battle, attack, [RED])

	assert_true(I.fired(battle))


func test_chain_slash_treats_a_different_copy_and_the_upgraded_card_as_the_same_name() -> void:
	var first := _slash(1)
	var second := _slash(2)
	var upgraded := C.instance(3, CardCatalog.slash, true)
	var battle: Battle = I.versus(InscriptionCatalog.CHAIN_SLASH, InscriptionCatalog.PURSUIT, [first, second, upgraded], [RED, RED, RED])

	C.play(battle, first, [RED])
	C.play(battle, second, [RED])
	C.play(battle, upgraded, [RED])

	assert_false(I.fired(battle))


func test_chain_slash_does_not_count_a_card_that_dealt_no_direct_damage_even_if_an_enhanced_mana_hurt_the_enemy() -> void:
	var slash := _slash()
	var no_damage_definition := CardDefinition.create("test_attack_no_damage", "ダメージなしの攻撃", CardKind.ATTACK, CardStyle.COMMON, [CostSlot.RED], S.ActionEffect.new(func(_context: EffectContext) -> void: pass))
	var no_damage := CardInstance.new(9, no_damage_definition, false)
	var battle: Battle = I.versus(InscriptionCatalog.CHAIN_SLASH, InscriptionCatalog.PURSUIT, [slash, no_damage], [RED, BagToken.normal(RED, ManaEnhancement.ATTACK)])
	C.play(battle, slash, [RED])

	C.play(battle, no_damage, [BagToken.normal(RED, ManaEnhancement.ATTACK)])

	assert_eq(battle.enemy.hp, S.HP - 5 - ManaEnhancement.ATTACK_DAMAGE, "強化マナの独立ダメージは入っている")
	assert_false(I.fired(battle), "独立ダメージは連斬に数えない")


func test_chain_slash_ignores_non_attack_cards() -> void:
	var slash := _slash()
	var support := C.instance(5, CardCatalog.ignite)
	var battle: Battle = I.versus(InscriptionCatalog.CHAIN_SLASH, InscriptionCatalog.PURSUIT, [slash, support], [RED, YELLOW])

	C.play(battle, slash, [RED])
	C.play(battle, support, [YELLOW])

	assert_false(I.fired(battle), "点火は直接ダメージを与えるが補助カード")


# ---- 三彩 ----

func test_tricolor_needs_red_blue_and_yellow_in_the_same_turn() -> void:
	var slash := _slash()
	var defense := _defense()
	var support := _support()
	var battle: Battle = I.versus(InscriptionCatalog.TRICOLOR, InscriptionCatalog.PURSUIT, [slash, defense, support], [RED, BLUE, YELLOW])

	C.play(battle, slash, [RED])
	C.play(battle, defense, [BLUE])
	assert_false(I.fired(battle))
	C.play(battle, support, [YELLOW])

	assert_true(I.fired(battle))


func test_tricolor_counts_a_white_paid_as_the_missing_color() -> void:
	var slash := _slash()
	var defense := _defense()
	var support := _support()
	var battle: Battle = I.versus(InscriptionCatalog.TRICOLOR, InscriptionCatalog.PURSUIT, [slash, defense, support], [RED, BLUE, ManaColor.WHITE])

	C.play(battle, slash, [RED])
	C.play(battle, defense, [BLUE])
	I.play_ids(battle, support, [I.nth(battle, ManaColor.WHITE)] as Array[int], [YELLOW] as Array[int])

	assert_true(I.fired(battle))


# ---- 全力 ----

func test_full_power_needs_four_manas_in_total_including_extra_payments() -> void:
	var slash := _slash()
	var attack := _attack2()
	var defense := _defense()
	var three: Battle = I.versus(InscriptionCatalog.FULL_POWER, InscriptionCatalog.PURSUIT, [slash, attack, defense], [RED, RED, BLUE])
	C.play(three, slash, [RED])
	C.play(three, attack, [RED])
	C.play(three, defense, [BLUE])
	assert_false(I.fired(three))

	var four: Battle = I.versus(InscriptionCatalog.FULL_POWER, InscriptionCatalog.PURSUIT, [slash, attack, defense, C.instance(9, CardCatalog.ward)], [RED, RED, BLUE, BLUE])
	C.play(four, slash, [RED])
	C.play(four, attack, [RED])
	C.play(four, defense, [BLUE])
	assert_false(I.fired(four))
	C.play(four, four.hero.playables[3], [BLUE])
	assert_true(I.fired(four))


func test_full_power_counts_additional_payments_beyond_the_printed_cost() -> void:
	var tenjin := C.instance(6, CardCatalog.tenjin)
	var battle: Battle = I.versus(InscriptionCatalog.FULL_POWER, InscriptionCatalog.PURSUIT, [tenjin], [RED, RED, BLUE, YELLOW])

	assert_true(C.play_with(battle, tenjin, [RED, RED], null, [BLUE, YELLOW]).is_ok())

	assert_true(I.fired(battle), "印字2＋追加2で4マナ")


# ---- 鉄壁 ----

func test_iron_wall_needs_eight_barrier_gained_in_total_this_turn() -> void:
	var ward1 := C.instance(5, CardCatalog.ward)
	var ward2 := C.instance(6, CardCatalog.ward)
	var defense := _defense()
	var seven: Battle = I.versus(InscriptionCatalog.IRON_WALL, InscriptionCatalog.PURSUIT, [ward1, defense], [BLUE, BLUE])
	C.play(seven, ward1, [BLUE])
	C.play(seven, defense, [BLUE])
	assert_eq(seven.hero.turn_record.barrier_gained, 7)
	assert_false(I.fired(seven))

	var eight: Battle = I.versus(InscriptionCatalog.IRON_WALL, InscriptionCatalog.PURSUIT, [ward1, ward2], [BLUE, BLUE])
	C.play(eight, ward1, [BLUE])
	assert_false(I.fired(eight))
	C.play(eight, ward2, [BLUE])
	assert_eq(eight.hero.turn_record.barrier_gained, 8)
	assert_true(I.fired(eight))


func test_iron_wall_counts_barrier_from_a_defense_enhanced_mana_too() -> void:
	var ward1 := C.instance(5, CardCatalog.ward)
	var battle: Battle = I.versus(InscriptionCatalog.IRON_WALL, InscriptionCatalog.PURSUIT, [ward1], [BagToken.normal(BLUE, ManaEnhancement.DEFENSE)])

	C.play(battle, ward1, [BagToken.normal(BLUE, ManaEnhancement.DEFENSE)])

	assert_eq(battle.hero.turn_record.barrier_gained, 4 + ManaEnhancement.DEFENSE_BARRIER)
	assert_true(I.fired(battle))
