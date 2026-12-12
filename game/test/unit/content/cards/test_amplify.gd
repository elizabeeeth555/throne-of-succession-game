extends GutTest
## 増幅（黄＋任意1を異なる実マナ2個で支払い、次の正の直接ダメージの基礎値を1.5倍（強化後1.8倍・切り捨て））。
## バリアは対象外、ダメージのないカードでは消費しない、次の自ターン終了まで、二重付与なし。初代王のデッキは通常版。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


## 英雄の自ターンの途中（抽選数を当ターン抽選分の個数に合わせる）。hero_bag は英雄の袋の補充用構成（次の自ターンに引く色を決めたいとき）。
func _turn(hand: Array, available: Array, hero_bag: Array = []) -> Battle:
	var overrides := {"draw_count": maxi(S.DRAW_COUNT, available.size())}
	if not hero_bag.is_empty():
		overrides["bag_composition"] = hero_bag
	return C.hero_turn(hand, available, [], S.HP, null, overrides)


func test_it_multiplies_the_base_of_the_next_positive_direct_damage_by_1_5_and_rounds_down() -> void:
	var amplify := C.instance(1, CardCatalog.amplify)
	var heavy := C.instance(2, CardCatalog.heavy_blow)
	var battle: Battle = _turn([amplify, heavy], [ManaColor.YELLOW, ManaColor.BLUE, ManaColor.RED, ManaColor.RED])

	C.play(battle, amplify, [ManaColor.YELLOW, ManaColor.BLUE])
	C.play(battle, heavy, [ManaColor.RED, ManaColor.RED])

	# 11×1.5＝16.5→16。かけたところで消費する。
	assert_eq(battle.enemy.hp, S.HP - 16)
	assert_eq(battle.hero.pending_effects.size(), 0)


func test_the_upgraded_version_multiplies_by_1_8() -> void:
	var amplify := C.instance(1, CardCatalog.amplify, true)
	var heavy := C.instance(2, CardCatalog.heavy_blow)
	var battle: Battle = _turn([amplify, heavy], [ManaColor.YELLOW, ManaColor.BLUE, ManaColor.RED, ManaColor.RED])

	C.play(battle, amplify, [ManaColor.YELLOW, ManaColor.BLUE])
	C.play(battle, heavy, [ManaColor.RED, ManaColor.RED])

	# 11×1.8＝19.8→19。
	assert_eq(battle.enemy.hp, S.HP - 19)


func test_it_multiplies_only_the_next_card() -> void:
	var amplify := C.instance(1, CardCatalog.amplify)
	var slash := C.instance(2, CardCatalog.slash)
	var second_slash := C.instance(3, CardCatalog.slash)
	var battle: Battle = _turn([amplify, slash, second_slash], [ManaColor.YELLOW, ManaColor.BLUE, ManaColor.RED, ManaColor.RED])

	C.play(battle, amplify, [ManaColor.YELLOW, ManaColor.BLUE])
	C.play(battle, slash, [ManaColor.RED])
	C.play(battle, second_slash, [ManaColor.RED])

	# 5×1.5＝7.5→7、2枚目はそのまま5。
	assert_eq(battle.enemy.hp, S.HP - 7 - 5)


func test_barrier_is_not_a_target_and_a_card_without_damage_does_not_consume_it() -> void:
	var amplify := C.instance(1, CardCatalog.amplify)
	var ward := C.instance(2, CardCatalog.ward)
	var slash := C.instance(3, CardCatalog.slash)
	var battle: Battle = _turn([amplify, ward, slash], [ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.BLUE, ManaColor.RED])

	C.play(battle, amplify, [ManaColor.YELLOW, ManaColor.YELLOW])
	C.play(battle, ward, [ManaColor.BLUE])

	assert_eq(battle.hero.barrier, 4)
	assert_eq(battle.hero.pending_effects.size(), 1)
	assert_true(battle.hero.pending_effects[0] is AmplifyPending)

	C.play(battle, slash, [ManaColor.RED])
	assert_eq(battle.enemy.hp, S.HP - 7)
	assert_eq(battle.hero.pending_effects.size(), 0)


func test_the_multiplier_comes_first_and_the_additive_basic_support_after_it() -> void:
	var amplify := C.instance(1, CardCatalog.amplify)
	var support := C.instance(2, CardCatalog.basic_support)
	var slash := C.instance(3, CardCatalog.slash)
	var battle: Battle = _turn([amplify, support, slash], [ManaColor.YELLOW, ManaColor.BLUE, ManaColor.YELLOW, ManaColor.RED])

	C.play(battle, amplify, [ManaColor.YELLOW, ManaColor.BLUE])
	# 別名の基本補助は使え、ダメージのない基本補助では増幅を消費しない。
	assert_true(C.can_play(battle, support, [ManaColor.YELLOW]))
	C.play(battle, support, [ManaColor.YELLOW])
	assert_eq(battle.hero.pending_effects.size(), 2)

	C.play(battle, slash, [ManaColor.RED])

	# 5×1.5＝7.5→7、＋2＝9（加算が先なら (5＋2)×1.5＝10.5→10）。
	assert_eq(battle.enemy.hp, S.HP - 9)
	assert_eq(battle.hero.pending_effects.size(), 0)


func test_it_is_paid_with_yellow_and_any_of_different_individuals_and_cannot_be_used_without_yellow() -> void:
	var amplify := C.instance(1, CardCatalog.amplify)
	var battle: Battle = _turn([amplify], [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW])
	var yellow: int = battle.hero.available_mana[2].id

	assert_false(battle.can_play(PlayRequest.new(amplify.key, [yellow, yellow] as Array[int])))
	assert_false(C.can_play(battle, amplify, [ManaColor.RED, ManaColor.BLUE]))
	assert_true(C.can_play(battle, amplify, [ManaColor.YELLOW, ManaColor.RED]))


func test_while_an_unconsumed_amplify_remains_amplify_cannot_be_used_even_in_the_next_own_turn() -> void:
	var amplify := C.instance(1, CardCatalog.amplify)
	var second := C.instance(2, CardCatalog.amplify)
	var battle: Battle = _turn([amplify, second], [ManaColor.YELLOW, ManaColor.BLUE, ManaColor.YELLOW, ManaColor.RED], [ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW])

	C.play(battle, amplify, [ManaColor.YELLOW, ManaColor.BLUE])
	assert_false(C.can_play(battle, second, [ManaColor.YELLOW, ManaColor.RED]))

	battle.end_turn([])
	battle.end_turn([])
	assert_false(C.can_play(battle, amplify, [ManaColor.YELLOW, ManaColor.YELLOW]))


func test_it_also_multiplies_an_attack_of_the_next_own_turn() -> void:
	var amplify := C.instance(1, CardCatalog.amplify)
	var slash := C.instance(2, CardCatalog.slash)
	var battle: Battle = _turn([amplify, slash], [ManaColor.YELLOW, ManaColor.YELLOW], [ManaColor.RED, ManaColor.RED, ManaColor.RED])

	C.play(battle, amplify, [ManaColor.YELLOW, ManaColor.YELLOW])
	battle.end_turn([])
	battle.end_turn([])
	assert_eq(battle.hero.pending_effects.size(), 1)
	assert_true(battle.hero.pending_effects[0] is AmplifyPending)

	C.play(battle, slash, [ManaColor.RED])
	assert_eq(battle.enemy.hp, S.HP - 7)
	assert_eq(battle.hero.pending_effects.size(), 0)


func test_if_unused_it_expires_at_the_end_of_the_owners_next_own_turn() -> void:
	var amplify := C.instance(1, CardCatalog.amplify)
	var battle: Battle = _turn([amplify], [ManaColor.YELLOW, ManaColor.YELLOW])

	C.play(battle, amplify, [ManaColor.YELLOW, ManaColor.YELLOW])
	battle.end_turn([])
	battle.end_turn([])
	assert_eq(battle.hero.pending_effects.size(), 1)
	assert_eq(battle.hero.pending_effects[0].expiry(), PendingEffectExpiry.OWNER_NEXT_TURN_END)

	battle.end_turn([])
	assert_eq(battle.hero.pending_effects.size(), 0)


func test_it_is_declared_as_a_pending_effect_only_card_under_a_name_different_from_basic_support() -> void:
	var effect := CardCatalog.amplify.effect as AmplifyEffect

	assert_true(effect.declares_pending_effect())
	assert_eq(effect.pending_effect_key(), "amplify")
	assert_ne(effect.pending_effect_key(), PendingEffectKeys.BASIC_SUPPORT)
	assert_false(effect.has_immediate_effect())
	assert_eq([effect.multiplier_percent.normal, effect.multiplier_percent.upgraded], [150, 180])


func test_a_negative_multiplier_is_refused() -> void:
	assert_null(AmplifyEffect.create(Upgradable.new(150, -1)))
	assert_push_error_count(1)
