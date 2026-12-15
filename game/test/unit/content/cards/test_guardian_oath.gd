extends GutTest
## 守護の誓い（青1・防御。バリア3、自ターン中以後別カード使用ごとに本体解決後バリア2。自身を数えず再帰・重複なし。特殊強化は自ターン終了時の現バリア半分を通常ダメージ）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


func test_it_gains_barrier_3_attaches_the_effect_until_the_end_of_the_own_turn_and_does_not_count_itself() -> void:
	var oath := C.instance(1, CardCatalog.guardian_oath)
	var battle: Battle = C.versus([oath], [ManaColor.BLUE])

	C.play(battle, oath, [ManaColor.BLUE])

	assert_eq(battle.hero.barrier, 3)
	assert_eq(C.keys_of(battle.hero.pending_effects), ["guardian_oath"])
	assert_eq(battle.hero.pending_effects[0].expiry(), PendingEffectExpiry.OWNER_TURN_END)


func test_every_other_card_used_afterwards_gains_2_barrier_after_its_body() -> void:
	var oath := C.instance(1, CardCatalog.guardian_oath)
	var ward := C.instance(2, CardCatalog.ward)
	var slash := C.instance(3, CardCatalog.slash)
	var battle: Battle = C.versus([oath, ward, slash], [ManaColor.BLUE, ManaColor.BLUE, ManaColor.RED])
	C.play(battle, oath, [ManaColor.BLUE])

	C.play(battle, ward, [ManaColor.BLUE])
	assert_eq(battle.hero.barrier, 3 + 4 + 2)
	C.play(battle, slash, [ManaColor.RED])

	assert_eq(battle.hero.barrier, 3 + 4 + 2 + 2)
	assert_eq(battle.enemy.hp, S.HP - 5)


func test_cards_used_before_it_are_not_counted() -> void:
	var ward := C.instance(1, CardCatalog.ward)
	var oath := C.instance(2, CardCatalog.guardian_oath)
	var battle: Battle = C.versus([ward, oath], [ManaColor.BLUE, ManaColor.BLUE])
	C.play(battle, ward, [ManaColor.BLUE])

	C.play(battle, oath, [ManaColor.BLUE])

	assert_eq(battle.hero.barrier, 4 + 3)


func test_the_barrier_gain_is_not_boosted_by_a_next_card_bonus() -> void:
	var oath := C.instance(1, CardCatalog.guardian_oath)
	var support := C.instance(2, CardCatalog.basic_support)
	var ward := C.instance(3, CardCatalog.ward)
	var battle: Battle = C.versus([oath, support, ward], [ManaColor.BLUE, ManaColor.YELLOW, ManaColor.BLUE])
	C.play(battle, oath, [ManaColor.BLUE])
	C.play(battle, support, [ManaColor.YELLOW])

	C.play(battle, ward, [ManaColor.BLUE])

	# 結界4＋基本補助2。誓いのバリアは本体によらないので加算を受けず、2のまま（支援の使用でも2）。
	assert_eq(battle.hero.barrier, 3 + 2 + (4 + 2) + 2)


func test_a_second_oath_only_gains_barrier_and_the_effect_does_not_overlap() -> void:
	var first := C.instance(1, CardCatalog.guardian_oath)
	var second := C.instance(2, CardCatalog.guardian_oath)
	var ward := C.instance(3, CardCatalog.ward)
	var battle: Battle = C.versus([first, second, ward], [ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE])
	C.play(battle, first, [ManaColor.BLUE])
	var effect: PendingEffect = battle.hero.pending_effects[0]

	assert_true(C.can_play(battle, second, [ManaColor.BLUE]))
	C.play(battle, second, [ManaColor.BLUE])
	assert_same(battle.hero.pending_effects[0], effect)
	assert_eq(battle.hero.barrier, 3 + 3 + 2)
	C.play(battle, ward, [ManaColor.BLUE])

	assert_eq(battle.hero.barrier, 3 + 3 + 2 + 4 + 2)


func test_it_expires_at_the_end_of_the_own_turn_and_the_normal_version_deals_no_damage() -> void:
	var oath := C.instance(1, CardCatalog.guardian_oath)
	var battle: Battle = C.versus([oath], [ManaColor.BLUE])
	C.play(battle, oath, [ManaColor.BLUE])

	battle.end_turn([])

	assert_eq(battle.hero.pending_effects.size(), 0)
	assert_eq(battle.enemy.hp, S.HP)


func test_the_upgraded_version_deals_half_the_current_barrier_rounded_down_as_normal_damage_at_the_end_of_the_turn() -> void:
	var oath := C.instance(1, CardCatalog.guardian_oath, true)
	var ward := C.instance(2, CardCatalog.ward)
	var battle: Battle = C.versus([oath, ward], [ManaColor.BLUE, ManaColor.BLUE])
	C.play(battle, oath, [ManaColor.BLUE])
	C.play(battle, ward, [ManaColor.BLUE])
	assert_eq(battle.hero.barrier, 3 + 4 + 2)

	battle.end_turn([])

	# 9の半分＝4。バリアは消費しない。
	assert_eq(battle.enemy.hp, S.HP - 4)
	assert_eq(battle.hero.barrier, 9)


func test_the_end_of_turn_damage_is_normal_so_the_enemy_barrier_absorbs_it() -> void:
	var oath := C.instance(1, CardCatalog.guardian_oath, true)
	var battle: Battle = C.versus([oath], [ManaColor.BLUE], {}, {"barrier": 1})
	C.play(battle, oath, [ManaColor.BLUE])

	battle.end_turn([])

	# バリア3の半分＝1を、敵のバリア1が吸収する。
	assert_eq([battle.enemy.hp, battle.enemy.barrier], [S.HP, 0])


func test_the_end_of_turn_damage_can_end_the_battle_and_the_turn_does_not_pass() -> void:
	var oath := C.instance(1, CardCatalog.guardian_oath, true)
	var battle: Battle = C.versus([oath], [ManaColor.BLUE], {"barrier": 20}, {"hp": 5})
	C.play(battle, oath, [ManaColor.BLUE])

	assert_eq(battle.end_turn([]), "")

	assert_eq(battle.winner, Side.HERO)
	assert_eq(battle.active_side, Side.HERO)
