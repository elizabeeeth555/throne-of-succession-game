extends GutTest
## 連刃・終撃・王断・盾打・護壁解放（M4-CARD-001。基礎値・条件・強化後の値）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


func test_chain_blade_deals_the_base_damage_when_no_other_card_reduced_the_enemy() -> void:
	for case in [[false, 4], [true, 6]]:
		var blade := C.instance(1, CardCatalog.chain_blade, case[0])
		var battle: Battle = C.versus([blade], [ManaColor.RED])

		C.play(battle, blade, [ManaColor.RED])

		assert_eq(battle.enemy.hp, S.HP - case[1])


func test_chain_blade_deals_more_after_another_cards_direct_damage_reduced_the_enemy_hp() -> void:
	for case in [[false, 7], [true, 9]]:
		var slash := C.instance(1, CardCatalog.slash)
		var blade := C.instance(2, CardCatalog.chain_blade, case[0])
		var battle: Battle = C.versus([slash, blade], [ManaColor.RED, ManaColor.RED])

		C.play(battle, slash, [ManaColor.RED])
		C.play(battle, blade, [ManaColor.RED])

		assert_eq(battle.enemy.hp, S.HP - 5 - case[1])


func test_chain_blade_counts_damage_that_only_reduced_the_enemy_barrier() -> void:
	var slash := C.instance(1, CardCatalog.slash)
	var blade := C.instance(2, CardCatalog.chain_blade)
	var battle: Battle = C.versus([slash, blade], [ManaColor.RED, ManaColor.RED], {}, {"barrier": 10})

	C.play(battle, slash, [ManaColor.RED])
	assert_eq([battle.enemy.hp, battle.enemy.barrier], [S.HP, 5])
	C.play(battle, blade, [ManaColor.RED])

	assert_eq([battle.enemy.hp, battle.enemy.barrier], [S.HP - 2, 0])


func test_chain_blade_does_not_count_a_card_that_dealt_no_damage_but_counts_the_direct_damage_of_a_support_card() -> void:
	var ward := C.instance(1, CardCatalog.ward)
	var blade := C.instance(2, CardCatalog.chain_blade)
	var battle: Battle = C.versus([ward, blade], [ManaColor.BLUE, ManaColor.RED])
	C.play(battle, ward, [ManaColor.BLUE])
	C.play(battle, blade, [ManaColor.RED])
	assert_eq(battle.enemy.hp, S.HP - 4)

	var ignite := C.instance(1, CardCatalog.ignite)
	var second_blade := C.instance(2, CardCatalog.chain_blade)
	var other: Battle = C.versus([ignite, second_blade], [ManaColor.YELLOW, ManaColor.RED])
	C.play(other, ignite, [ManaColor.YELLOW])
	# 点火の待機中は、次のカードの支払いの赤から返却する1個を選ぶ。
	C.play_with(other, second_blade, [ManaColor.RED], null, [], {PendingEffectKeys.IGNITE: S.ids(other, [ManaColor.RED])[0]})
	assert_eq(other.enemy.hp, S.HP - 1 - 7)


func test_chain_blade_does_not_count_its_own_damage() -> void:
	var blade := C.instance(1, CardCatalog.chain_blade)
	var second_blade := C.instance(2, CardCatalog.chain_blade)
	var battle: Battle = C.versus([blade, second_blade], [ManaColor.RED, ManaColor.RED])

	C.play(battle, blade, [ManaColor.RED])
	C.play(battle, second_blade, [ManaColor.RED])

	assert_eq(battle.enemy.hp, S.HP - 4 - 7)


func test_finisher_adds_4_per_other_card_used_before_it() -> void:
	for case in [[false, 4], [true, 7]]:
		var ward := C.instance(1, CardCatalog.ward)
		var slash := C.instance(2, CardCatalog.slash)
		var finisher := C.instance(3, CardCatalog.finisher, case[0])
		var battle: Battle = C.versus([ward, slash, finisher], [ManaColor.BLUE, ManaColor.RED, ManaColor.RED, ManaColor.RED])

		C.play(battle, ward, [ManaColor.BLUE])
		C.play(battle, slash, [ManaColor.RED])
		C.play(battle, finisher, [ManaColor.RED, ManaColor.RED])

		# 使用前の別のカードは2枚。
		assert_eq(battle.enemy.hp, S.HP - 5 - (case[1] + 8))


func test_finisher_as_the_first_card_deals_only_the_base() -> void:
	var finisher := C.instance(1, CardCatalog.finisher)
	var battle: Battle = C.versus([finisher], [ManaColor.RED, ManaColor.RED])

	C.play(battle, finisher, [ManaColor.RED, ManaColor.RED])

	assert_eq(battle.enemy.hp, S.HP - 4)


func test_king_cleave_costs_three_reds() -> void:
	var cleave := C.instance(1, CardCatalog.king_cleave)
	var battle: Battle = C.versus([cleave], [ManaColor.RED, ManaColor.RED, ManaColor.BLUE])

	assert_false(C.can_play(battle, cleave, [ManaColor.RED, ManaColor.RED, ManaColor.BLUE]))
	assert_eq(CardCatalog.king_cleave.cost, [CostSlot.RED, CostSlot.RED, CostSlot.RED] as Array[int])


func test_shield_bash_adds_half_the_current_barrier_rounded_down_without_spending_it() -> void:
	for case in [[false, 0, 3], [false, 7, 6], [true, 7, 8], [false, 20, 10], [true, 20, 12]]:
		var bash := C.instance(1, CardCatalog.shield_bash, case[0])
		var battle: Battle = C.versus([bash], [ManaColor.RED], {"barrier": case[1]})

		C.play(battle, bash, [ManaColor.RED])

		assert_eq(battle.enemy.hp, S.HP - case[2], str(case))
		assert_eq(battle.hero.barrier, case[1], "バリアは消費しない")


func test_barrier_release_spends_the_whole_barrier_and_adds_it_to_the_damage() -> void:
	for case in [[false, 6, 14], [true, 6, 17], [false, 0, 8], [true, 0, 11]]:
		var release := C.instance(1, CardCatalog.barrier_release, case[0])
		var battle: Battle = C.versus([release], [ManaColor.RED, ManaColor.BLUE], {"barrier": case[1]})

		C.play(battle, release, [ManaColor.RED, ManaColor.BLUE])

		assert_eq(battle.enemy.hp, S.HP - case[2], str(case))
		assert_eq(battle.hero.barrier, 0)


func test_barrier_release_total_is_the_base_so_a_multiplier_applies_to_it() -> void:
	var amplify := C.instance(1, CardCatalog.amplify)
	var release := C.instance(2, CardCatalog.barrier_release)
	var battle: Battle = C.versus([amplify, release], [ManaColor.YELLOW, ManaColor.BLUE, ManaColor.RED, ManaColor.BLUE], {"barrier": 6})

	C.play(battle, amplify, [ManaColor.YELLOW, ManaColor.BLUE])
	C.play(battle, release, [ManaColor.RED, ManaColor.BLUE])

	# （8＋6）×1.5＝21。
	assert_eq(battle.enemy.hp, S.HP - 21)


func test_barrier_release_is_an_attack_card_costing_red_and_any() -> void:
	assert_eq(CardCatalog.barrier_release.kind, CardKind.ATTACK)
	assert_eq(CardCatalog.barrier_release.cost, [CostSlot.RED, CostSlot.ANY] as Array[int])
