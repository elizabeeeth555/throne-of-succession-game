extends GutTest
## 戦火（黄1・補助。自ターン中、以後の攻撃カードの直接ダメージ+3。重複なし。特殊強化は初回+3、以後攻撃カード使用ごとに次の加算+1）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


func test_it_attaches_the_bonus_until_the_end_of_the_own_turn_and_has_no_immediate_effect() -> void:
	var warfire := C.instance(1, CardCatalog.warfire)
	var battle: Battle = C.versus([warfire], [ManaColor.YELLOW])

	C.play(battle, warfire, [ManaColor.YELLOW])

	assert_eq(battle.enemy.hp, S.HP)
	assert_eq(battle.hero.barrier, 0)
	assert_eq(C.keys_of(battle.hero.pending_effects), ["warfire"])
	assert_eq(battle.hero.pending_effects[0].expiry(), PendingEffectExpiry.OWNER_TURN_END)
	assert_false(CardCatalog.warfire.effect.has_immediate_effect())


func test_every_later_attack_card_gets_plus_3_and_the_bonus_is_not_consumed() -> void:
	var warfire := C.instance(1, CardCatalog.warfire)
	var slash := C.instance(2, CardCatalog.slash)
	var second := C.instance(3, CardCatalog.slash)
	var battle: Battle = C.versus([warfire, slash, second], [ManaColor.YELLOW, ManaColor.RED, ManaColor.RED])
	C.play(battle, warfire, [ManaColor.YELLOW])

	C.play(battle, slash, [ManaColor.RED])
	C.play(battle, second, [ManaColor.RED])

	assert_eq(battle.enemy.hp, S.HP - 8 - 8)
	assert_eq(battle.hero.pending_effects.size(), 1)


func test_only_the_attack_cards_direct_damage_is_boosted_not_a_support_cards_or_earlier_cards() -> void:
	var slash := C.instance(1, CardCatalog.slash)
	var warfire := C.instance(2, CardCatalog.warfire)
	var ignite := C.instance(3, CardCatalog.ignite)
	var ward := C.instance(4, CardCatalog.ward)
	var battle: Battle = C.versus([slash, warfire, ignite, ward], [ManaColor.RED, ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.BLUE])

	C.play(battle, slash, [ManaColor.RED])
	C.play(battle, warfire, [ManaColor.YELLOW])
	C.play(battle, ignite, [ManaColor.YELLOW])
	C.play(battle, ward, [ManaColor.BLUE])

	# 戦火より前の斬撃は5、点火（補助）は1のまま、結界のバリアも4のまま。
	assert_eq(battle.enemy.hp, S.HP - 5 - 1)
	assert_eq(battle.hero.barrier, 4)


func test_it_cannot_be_used_again_while_it_remains() -> void:
	var first := C.instance(1, CardCatalog.warfire)
	var second := C.instance(2, CardCatalog.warfire)
	var battle: Battle = C.versus([first, second], [ManaColor.YELLOW, ManaColor.YELLOW])
	C.play(battle, first, [ManaColor.YELLOW])

	assert_false(C.can_play(battle, second, [ManaColor.YELLOW]))


func test_the_upgraded_bonus_grows_by_1_after_each_attack_card() -> void:
	var warfire := C.instance(1, CardCatalog.warfire, true)
	var slash := C.instance(2, CardCatalog.slash)
	var second := C.instance(3, CardCatalog.slash)
	var third := C.instance(4, CardCatalog.slash)
	var battle: Battle = C.versus([warfire, slash, second, third], [ManaColor.YELLOW, ManaColor.RED, ManaColor.RED, ManaColor.RED])
	C.play(battle, warfire, [ManaColor.YELLOW])

	C.play(battle, slash, [ManaColor.RED])
	C.play(battle, second, [ManaColor.RED])
	C.play(battle, third, [ManaColor.RED])

	assert_eq(battle.enemy.hp, S.HP - (5 + 3) - (5 + 4) - (5 + 5))
	assert_eq(battle.hero.pending_effects.size(), 1)


func test_a_non_attack_card_does_not_grow_the_upgraded_bonus() -> void:
	var warfire := C.instance(1, CardCatalog.warfire, true)
	var ward := C.instance(2, CardCatalog.ward)
	var slash := C.instance(3, CardCatalog.slash)
	var battle: Battle = C.versus([warfire, ward, slash], [ManaColor.YELLOW, ManaColor.BLUE, ManaColor.RED])
	C.play(battle, warfire, [ManaColor.YELLOW])
	C.play(battle, ward, [ManaColor.BLUE])

	C.play(battle, slash, [ManaColor.RED])

	assert_eq(battle.enemy.hp, S.HP - 8)


func test_it_expires_at_the_end_of_the_own_turn() -> void:
	var warfire := C.instance(1, CardCatalog.warfire)
	var battle: Battle = C.versus([warfire], [ManaColor.YELLOW])
	C.play(battle, warfire, [ManaColor.YELLOW])

	battle.end_turn([])

	assert_eq(battle.hero.pending_effects.size(), 0)
