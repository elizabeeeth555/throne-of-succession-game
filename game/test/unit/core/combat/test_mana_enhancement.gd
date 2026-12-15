extends GutTest
## 強化マナ（M4-BAT-003）：支払い時に攻撃強化は通常4ダメージ、防御強化はバリア4。元の属性は変えず、カード本体とは独立した発生源。
## 抽選・保存だけでは発動せず、返却後の再支払いでも発動する。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

const RED_ATTACK: int = ManaColor.RED | (ManaEnhancement.ATTACK << 3)
const BLUE_ATTACK: int = ManaColor.BLUE | (ManaEnhancement.ATTACK << 3)
const BLUE_DEFENSE: int = ManaColor.BLUE | (ManaEnhancement.DEFENSE << 3)
const RED_DEFENSE: int = ManaColor.RED | (ManaEnhancement.DEFENSE << 3)


func test_the_token_constants_in_this_test_match_the_encoding() -> void:
	assert_eq(RED_ATTACK, BagToken.normal(ManaColor.RED, ManaEnhancement.ATTACK))
	assert_eq(BLUE_DEFENSE, BagToken.normal(ManaColor.BLUE, ManaEnhancement.DEFENSE))


func test_paying_an_attack_enhanced_mana_deals_4_normal_damage_after_the_card_body() -> void:
	var slash := C.instance(1, CardCatalog.slash)
	var battle: Battle = C.versus([slash], [RED_ATTACK])

	assert_true(C.play(battle, slash, [RED_ATTACK]).is_ok())

	assert_eq(battle.enemy.hp, S.HP - 5 - 4)
	var events: Array[ManaEvent] = battle.mana_events
	assert_eq(events.size(), 1)
	assert_eq(events[0].kind, ManaEvent.Kind.ENHANCED_ATTACK)
	assert_eq(events[0].amount, 4)


func test_paying_a_defense_enhanced_mana_gains_4_barrier_and_keeps_the_original_color() -> void:
	var ward := C.instance(1, CardCatalog.ward)
	var battle: Battle = C.versus([ward], [BLUE_DEFENSE])

	# 元の属性（青）のまま、青の枠を払える。
	assert_true(C.play(battle, ward, [ManaColor.BLUE]).is_ok())

	assert_eq(battle.hero.barrier, 4 + 4)
	assert_eq(battle.hero.turn_record.barrier_gained, 4 + 4)


func test_the_damage_is_normal_so_the_enemy_barrier_absorbs_it_first() -> void:
	var slash := C.instance(1, CardCatalog.slash)
	var battle: Battle = C.versus([slash], [RED_ATTACK], {}, {"barrier": 7})

	C.play(battle, slash, [ManaColor.RED])

	# 本体5と強化4を、バリア7が順に吸収する（7→2→0、はみ出した2がHPへ）。
	assert_eq(battle.enemy.barrier, 0)
	assert_eq(battle.enemy.hp, S.HP - 2)


func test_each_enhanced_mana_in_the_payment_resolves_in_payment_order() -> void:
	var heavy := C.instance(1, CardCatalog.heavy_blow)
	var battle: Battle = C.versus([heavy], [RED_ATTACK, RED_DEFENSE])

	C.play(battle, heavy, [RED_ATTACK, RED_DEFENSE])

	assert_eq(battle.enemy.hp, S.HP - 11 - 4)
	assert_eq(battle.hero.barrier, 4)
	assert_eq(battle.mana_events.map(func(e: ManaEvent) -> int: return e.kind), [ManaEvent.Kind.ENHANCED_ATTACK, ManaEvent.Kind.ENHANCED_BARRIER])


func test_drawing_and_saving_alone_do_not_trigger_it() -> void:
	var battle: Battle = C.versus([], [RED_ATTACK, ManaColor.BLUE])
	var saved: Array[int] = [battle.hero.available_mana[0].id]

	assert_eq(battle.end_turn(saved), "")
	battle.end_turn([])

	assert_eq(battle.enemy.hp, S.HP)
	assert_eq(battle.mana_events.size(), 0)
	# 保存しても強化は変わらず、持ち越し分として使える。
	var carried: Mana = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.is_carried)[0]
	assert_eq(carried.enhancement, ManaEnhancement.ATTACK)
	assert_eq(carried.color, ManaColor.RED)


func test_a_returned_enhanced_mana_triggers_again_when_paid_again() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var slash := C.instance(2, CardCatalog.slash)
	var second := C.instance(3, CardCatalog.slash)
	var battle: Battle = C.versus([ignite, slash, second], [ManaColor.YELLOW, RED_ATTACK])
	C.play(battle, ignite, [ManaColor.YELLOW])
	var red: int = S.ids(battle, [ManaColor.RED])[0]

	C.play_with(battle, slash, [ManaColor.RED], null, [], {"ignite": red})
	C.play(battle, second, [ManaColor.RED])

	assert_eq(battle.enemy.hp, S.HP - 1 - (5 + 4) - (5 + 4))
	assert_eq(battle.mana_events.size(), 2)


func test_it_does_not_count_as_a_card_effect_so_chain_blade_is_not_boosted_by_it() -> void:
	var ward := C.instance(1, CardCatalog.ward)
	var chain := C.instance(2, CardCatalog.chain_blade)
	var battle: Battle = C.versus([ward, chain], [BLUE_ATTACK, ManaColor.RED])

	C.play(battle, ward, [ManaColor.BLUE])
	assert_eq(battle.enemy.hp, S.HP - 4)
	C.play(battle, chain, [ManaColor.RED])

	# 連刃は別のカードの直接ダメージが条件。強化マナの4ダメージは数えない（基礎4のまま）。
	assert_eq(battle.enemy.hp, S.HP - 4 - 4)


func test_the_multiplier_does_not_apply_to_it() -> void:
	var amplify := C.instance(1, CardCatalog.amplify)
	var slash := C.instance(2, CardCatalog.slash)
	var battle: Battle = C.versus([amplify, slash], [ManaColor.YELLOW, ManaColor.BLUE, RED_ATTACK])
	C.play(battle, amplify, [ManaColor.YELLOW, ManaColor.BLUE])
	assert_eq(battle.enemy.hp, S.HP)

	C.play(battle, slash, [RED_ATTACK])

	# 本体は 5×1.5 の切り捨てで7、強化マナは常に4。増幅は強化マナのダメージで消費されない。
	assert_eq(battle.enemy.hp, S.HP - 7 - 4)


func test_the_enhancement_barrier_is_not_raised_by_the_next_card_bonus() -> void:
	var support := C.instance(1, CardCatalog.basic_support)
	var ward := C.instance(2, CardCatalog.ward)
	var battle: Battle = C.versus([support, ward], [ManaColor.YELLOW, BLUE_DEFENSE])
	C.play(battle, support, [ManaColor.YELLOW])

	C.play(battle, ward, [ManaColor.BLUE])

	assert_eq(battle.hero.barrier, 4 + 2 + 4)


func test_nothing_after_the_card_body_is_resolved_once_the_body_decides_the_battle() -> void:
	var slash := C.instance(1, CardCatalog.slash)
	var battle: Battle = C.versus([slash], [RED_ATTACK], {}, {"hp": 5})

	C.play(battle, slash, [ManaColor.RED])

	assert_eq(battle.winner, Side.HERO)
	assert_eq(battle.mana_events.size(), 0)


func test_a_lethal_enhancement_stops_the_remaining_enhanced_mana() -> void:
	var heavy := C.instance(1, CardCatalog.heavy_blow)
	var battle: Battle = C.versus([heavy], [RED_ATTACK, RED_ATTACK], {}, {"hp": 12})

	C.play(battle, heavy, [RED_ATTACK, RED_ATTACK])

	assert_eq(battle.winner, Side.HERO)
	assert_eq(battle.enemy.hp, 0)
	assert_eq(battle.mana_events.size(), 1)


func test_the_enhancement_damage_is_not_a_direct_attack_so_intercept_and_parry_do_not_react() -> void:
	var slash := C.instance(1, CardCatalog.slash)
	var enemy_barrier: int = 20
	var battle: Battle = C.versus([slash], [RED_ATTACK], {}, {"barrier": enemy_barrier})

	C.play(battle, slash, [ManaColor.RED])

	var result: DamageResult = battle.mana_events[0].damage
	assert_eq(result.barrier_damage, 4)
	var context := DamageContext.create(Side.HERO, null, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)
	assert_false(context.is_direct_attack())
	assert_null(context.card_kind())
