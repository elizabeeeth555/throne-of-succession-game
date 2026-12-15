extends GutTest
## 刻印の効果10種と初期刻印の専用弱効果3種（M4-INS-001。初回試遊値）。
## 発動は布石（プール由来1個）で起こす：持ち越しの赤で斬撃（5ダメージ）を使うと、そのカードの解決後に発動する。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")
const I = preload("res://test/unit/content/inscriptions/inscription_test_support.gd")

const RED := ManaColor.RED
const BLUE := ManaColor.BLUE
const YELLOW := ManaColor.YELLOW


## 持ち越しの赤で斬撃（id1）を使うと effect が発動する戦闘。手札は slash に続けて cards。available は当ターン抽選分。
func _fire_on_slash(effect: String, cards: Array, available: Array, enemy: Dictionary = {}, hero: Dictionary = {}) -> Dictionary:
	var slash := C.instance(1, CardCatalog.slash)
	var overrides: Dictionary = {"carried": [RED]}
	overrides.merge(hero, true)
	var battle: Battle = I.versus(InscriptionCatalog.GROUNDWORK, effect, [slash] + cards, available, overrides, enemy)
	return {"battle": battle, "slash": slash}


func _slash_dealt() -> int:
	return 5


# ---- 追撃・猛撃・初期の力 ----

func test_pursuit_deals_3_independent_normal_damage_after_the_card() -> void:
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.PURSUIT, [], [])
	var battle: Battle = f["battle"]

	C.play(battle, f["slash"], [RED])

	assert_true(I.fired(battle))
	assert_eq(battle.enemy.hp, S.HP - _slash_dealt() - 3)


func test_smash_deals_7_and_starter_damage_deals_1() -> void:
	for case in [[InscriptionCatalog.SMASH, 7], [HeroLoadout.STARTER_DAMAGE, 1]]:
		var f: Dictionary = _fire_on_slash(case[0], [], [])
		var battle: Battle = f["battle"]

		C.play(battle, f["slash"], [RED])

		assert_eq(battle.enemy.hp, S.HP - _slash_dealt() - case[1], case[0])


func test_the_inscription_damage_is_normal_so_the_enemy_barrier_absorbs_it_first() -> void:
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.PURSUIT, [], [], {"barrier": 6})
	var battle: Battle = f["battle"]

	C.play(battle, f["slash"], [RED])

	# 斬撃5はバリア6を5削り、刻印の3はバリア1を削って残り2がHPに届く。
	assert_eq(battle.enemy.barrier, 0)
	assert_eq(battle.enemy.hp, S.HP - 2)


func test_the_inscription_damage_is_independent_not_a_direct_attack_and_not_recorded_as_body_damage() -> void:
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.PURSUIT, [], [])
	var battle: Battle = f["battle"]

	C.play(battle, f["slash"], [RED])

	var record: PlayRecord = battle.hero.turn_record.plays[0]
	assert_eq(record.body_damage.size(), 1)
	assert_eq(record.body_damage[0].hp_damage, 5)
	assert_not_null(record.inscription)


func test_the_inscription_damage_is_not_boosted_by_the_next_card_modifiers() -> void:
	# 基本補助（次のカードの正のダメージ＋2）が付いていても、刻印のダメージには乗らない（カード本体によらない値）。
	var support := C.instance(2, CardCatalog.basic_support)
	var slash := C.instance(1, CardCatalog.slash)
	var battle: Battle = I.versus(InscriptionCatalog.GROUNDWORK, InscriptionCatalog.PURSUIT, [support, slash], [YELLOW], {"carried": [RED]})
	C.play(battle, support, [YELLOW])

	C.play(battle, slash, [RED])

	assert_eq(battle.enemy.hp, S.HP - (5 + 2) - 3)


# ---- 加護・初期の護 ----

func test_protection_gives_3_barrier_and_starter_barrier_gives_1() -> void:
	for case in [[InscriptionCatalog.PROTECTION, 3], [HeroLoadout.STARTER_BARRIER, 1]]:
		var f: Dictionary = _fire_on_slash(case[0], [], [])
		var battle: Battle = f["battle"]

		C.play(battle, f["slash"], [RED])

		assert_eq(battle.hero.barrier, case[1], case[0])
		assert_eq(battle.hero.turn_record.barrier_gained, case[1], "得たバリアの履歴にも足す")


# ---- 増強・初期の技 ----

func test_empower_attaches_a_bonus_for_the_next_card_only_not_the_triggering_card() -> void:
	var attack := C.instance(2, CardCatalog.basic_attack)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.EMPOWER, [attack], [RED])
	var battle: Battle = f["battle"]

	C.play(battle, f["slash"], [RED])
	assert_eq(battle.enemy.hp, S.HP - 5, "発動したカード自身は加算されない")
	assert_eq(C.keys_of(battle.hero.pending_effects), ["inscription_empower"])
	assert_eq(battle.hero.pending_effects[0].expiry(), PendingEffectExpiry.OWNER_NEXT_TURN_END)

	C.play(battle, attack, [RED])
	assert_eq(battle.enemy.hp, S.HP - 5 - (4 + 3), "次のカードの正のダメージに+3")
	assert_eq(battle.hero.pending_effects.size(), 0, "次のカード1枚で消費")


func test_empower_also_adds_to_the_next_cards_barrier() -> void:
	var defense := C.instance(2, CardCatalog.basic_defense)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.EMPOWER, [defense], [BLUE])
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])

	C.play(battle, defense, [BLUE])

	assert_eq(battle.hero.barrier, 3 + 3)


func test_the_starter_technique_effect_adds_1_to_the_next_card() -> void:
	var attack := C.instance(2, CardCatalog.basic_attack)
	var f: Dictionary = _fire_on_slash(HeroLoadout.STARTER_NEXT_CARD_BONUS, [attack], [RED])
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	assert_eq(C.keys_of(battle.hero.pending_effects), ["inscription_starter_bonus"])

	C.play(battle, attack, [RED])

	assert_eq(battle.enemy.hp, S.HP - 5 - (4 + 1))


func test_the_next_card_effect_lasts_until_the_end_of_the_next_own_turn() -> void:
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.EMPOWER, [], [])
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])

	# 付けた自ターンの終了では失効せず、翌自ターンの終了で失効する。
	assert_eq(battle.end_turn([] as Array[int]), "")
	assert_eq(C.keys_of(battle.hero.pending_effects), ["inscription_empower"], "敵ターンを越えて残る")
	assert_eq(battle.end_turn([] as Array[int]), "")
	assert_eq(battle.active_side, Side.HERO)
	assert_eq(C.keys_of(battle.hero.pending_effects), ["inscription_empower"], "翌自ターンの途中も残る")
	assert_eq(battle.end_turn([] as Array[int]), "")
	assert_eq(battle.hero.pending_effects.size(), 0, "翌自ターンの終了で失効")


func test_the_next_card_consumes_the_effect_and_a_new_one_is_attached_without_stacking() -> void:
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.EMPOWER, [], [RED])
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	var first: PendingEffect = battle.hero.pending_effects[0]
	# 当ターン抽選の赤を保存して、翌自ターンの持ち越しにする（翌自ターンにも布石で発動させる）。
	assert_eq(battle.end_turn([I.nth(battle, RED)] as Array[int]), "")
	assert_eq(battle.end_turn([] as Array[int]), "")
	assert_eq(battle.active_side, Side.HERO)
	assert_eq(battle.hero.pending_effects.size(), 1)

	var carried: Mana = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.is_carried)[0]
	I.play_ids(battle, f["slash"], [carried.id] as Array[int])

	assert_true(I.fired(battle), "翌自ターンも発動する")
	assert_eq(battle.hero.pending_effects.size(), 1, "同名の待機効果は重ならない")
	assert_false(is_same(battle.hero.pending_effects[0], first), "前の待機効果は次のカードで消費され、新しく付く")


# ---- 破砕 ----

func test_shatter_removes_up_to_5_enemy_barrier_and_deals_no_damage_while_barrier_remains() -> void:
	# 斬撃5の後、敵のバリアが残っていれば最大5取り除く（ダメージではない）。
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.SHATTER, [], [], {"barrier": 20})
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	assert_eq(battle.enemy.barrier, 20 - 5 - 5)
	assert_eq(battle.enemy.hp, S.HP)

	var few: Dictionary = _fire_on_slash(InscriptionCatalog.SHATTER, [], [], {"barrier": 8})
	var few_battle: Battle = few["battle"]
	C.play(few_battle, few["slash"], [RED])
	assert_eq(few_battle.enemy.barrier, 0, "残り3は3だけ取り除いて0")
	assert_eq(few_battle.enemy.hp, S.HP, "バリアがあった間はHPは削らない")


func test_shatter_deals_2_normal_damage_when_the_enemy_has_no_barrier() -> void:
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.SHATTER, [], [])
	var battle: Battle = f["battle"]

	C.play(battle, f["slash"], [RED])

	assert_eq(battle.enemy.hp, S.HP - 5 - 2)


func test_shatter_checks_the_barrier_after_the_card_so_a_card_that_clears_it_leads_to_the_2_damage() -> void:
	# 敵のバリア5を斬撃5が削り切ると、刻印の判定時点でバリア0なので2ダメージ。
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.SHATTER, [], [], {"barrier": 5})
	var battle: Battle = f["battle"]

	C.play(battle, f["slash"], [RED])

	assert_eq(battle.enemy.hp, S.HP - 2)


# ---- 抽出 ----

func test_extract_draws_one_additional_mana_usable_this_turn() -> void:
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.EXTRACT, [], [RED])
	var battle: Battle = f["battle"]
	var before: int = battle.hero.available_mana.size()

	C.play(battle, f["slash"], [RED])

	assert_eq(battle.hero.available_mana.size(), before - 1 + 1, "使った1個の代わりに追加の1個")
	assert_false(battle.hero.available_mana[battle.hero.available_mana.size() - 1].is_carried, "当ターン抽選分として扱う")


# ---- 彩換 ----

func test_recolor_lets_one_mana_of_the_next_card_be_paid_as_any_color() -> void:
	var defense := C.instance(2, CardCatalog.basic_defense)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.RECOLOR, [defense], [RED])
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	assert_eq(C.keys_of(battle.hero.pending_effects), ["inscription_recolor"])
	var red: int = I.nth(battle, RED)

	assert_false(battle.can_play(PlayRequest.new(defense.key, [red] as Array[int])), "色の指定なしでは元の赤のまま")
	var request := PlayRequest.new(defense.key, [red] as Array[int], null, [] as Array[int], {}, [BLUE] as Array[int])
	assert_true(battle.can_play(request), "赤を青として払える")
	assert_true(battle.play(request).is_ok())

	assert_eq(battle.hero.barrier, 3)
	assert_eq(battle.hero.pending_effects.size(), 0, "次のカード1枚で消費")
	assert_eq(battle.hero.turn_record.plays[1].paid_colors, [BLUE] as Array[int], "履歴には払った色が残る")
	assert_eq(battle.hero.turn_record.plays[1].paid[0].color, RED, "マナ自体は赤のまま")


func test_recolor_allows_only_one_mana_to_be_paid_as_a_different_color() -> void:
	var guard := C.instance(2, CardCatalog.mirror_realm)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.RECOLOR, [guard], [RED, BLUE], {}, {"carried": [RED, RED]})
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	var carried_red: int = I.nth(battle, RED, 0)
	var drawn_red: int = I.nth(battle, RED, 1)
	var blue: int = I.nth(battle, BLUE)

	var two_reds := PlayRequest.new(guard.key, [carried_red, drawn_red] as Array[int], null, [] as Array[int], {}, [BLUE, BLUE] as Array[int])
	assert_false(battle.can_play(two_reds), "鏡界は青2枠。赤を2個とも青にはできない（1個まで）")
	var one_red := PlayRequest.new(guard.key, [carried_red, blue] as Array[int], null, [] as Array[int], {}, [BLUE, BLUE] as Array[int])
	assert_true(battle.can_play(one_red), "赤1個を青として、本物の青と合わせて払える")
	assert_false(battle.can_play(PlayRequest.new(guard.key, [carried_red, drawn_red] as Array[int], null, [] as Array[int], {}, [RED, RED] as Array[int])), "青枠は赤のままでは払えない")

	assert_true(battle.play(one_red).is_ok())
	var paid: Array[Mana] = battle.hero.turn_record.plays[1].paid
	assert_true(paid[0].is_carried, "持ち越しの資格を保つ")


func test_recolor_changes_only_the_paid_color_and_the_mana_keeps_enhancement_and_carried_property() -> void:
	var defense := C.instance(2, CardCatalog.basic_defense)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.RECOLOR, [defense], [BagToken.normal(RED, ManaEnhancement.ATTACK)])
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	var enhanced: int = battle.hero.available_mana[0].id
	var request := PlayRequest.new(defense.key, [enhanced] as Array[int], null, [] as Array[int], {}, [BLUE] as Array[int])

	assert_true(battle.play(request).is_ok())

	var paid: Mana = battle.hero.turn_record.plays[1].paid[0]
	assert_eq(paid.enhancement, ManaEnhancement.ATTACK)
	assert_eq(paid.color, RED)
	assert_eq(battle.enemy.hp, S.HP - 5 - ManaEnhancement.ATTACK_DAMAGE, "強化マナは元の属性（攻撃強化）で発動する")


func test_recolor_is_consumed_by_the_next_card_even_if_unused() -> void:
	var attack := C.instance(2, CardCatalog.basic_attack)
	var defense := C.instance(3, CardCatalog.basic_defense)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.RECOLOR, [attack, defense], [RED, RED])
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])

	C.play(battle, attack, [RED])

	assert_eq(battle.hero.pending_effects.size(), 0)
	var red: int = I.nth(battle, RED)
	assert_false(battle.can_play(PlayRequest.new(defense.key, [red] as Array[int], null, [] as Array[int], {}, [BLUE] as Array[int])), "消費後は赤で青を払えない")


func test_the_payment_options_include_the_recolored_payments_only_while_recolor_is_attached() -> void:
	var defense := C.instance(2, CardCatalog.basic_defense)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.RECOLOR, [defense], [RED])
	var battle: Battle = f["battle"]
	assert_eq(PaymentOptions.options_for(battle, defense.key).size(), 0, "発動前は赤しかなく、青を払えない")
	C.play(battle, f["slash"], [RED])

	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, defense.key)

	assert_eq(options.size(), 1)
	assert_eq(options[0].paid_colors, [BLUE] as Array[int])
	assert_eq(options[0].kinds[0].color, RED)
	assert_eq(options[0].kinds[0].paid_as, BLUE)


# ---- 穿孔 ----

func test_pierce_lets_up_to_5_of_the_next_attack_cards_direct_damage_pass_the_barrier() -> void:
	var attack := C.instance(2, CardCatalog.basic_attack)
	var heavy := C.instance(3, CardCatalog.heavy_blow)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.PIERCE, [attack, heavy], [RED, RED, RED], {"barrier": 40})
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	var barrier_before: int = battle.enemy.barrier
	assert_eq(C.keys_of(battle.hero.pending_effects), ["inscription_pierce"])

	C.play(battle, attack, [RED])
	assert_eq(battle.enemy.hp, S.HP - 4, "基本攻撃4のすべてが貫通")
	assert_eq(battle.enemy.barrier, barrier_before)
	assert_eq(battle.hero.pending_effects.size(), 0)

	C.play(battle, heavy, [RED, RED])
	assert_eq(battle.enemy.hp, S.HP - 4, "消費後は貫通しない")


func test_pierce_passes_at_most_5_and_does_not_increase_the_total() -> void:
	var heavy := C.instance(3, CardCatalog.heavy_blow)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.PIERCE, [heavy], [RED, RED], {"barrier": 40})
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	var barrier_before: int = battle.enemy.barrier

	C.play(battle, heavy, [RED, RED])

	assert_eq(S.HP - battle.enemy.hp, 5, "重撃11のうち5がHPへ")
	assert_eq(barrier_before - battle.enemy.barrier, 11 - 5, "残り6はバリアが吸収")


func test_pierce_is_not_consumed_by_a_non_attack_card_and_applies_to_the_next_attack() -> void:
	var defense := C.instance(2, CardCatalog.basic_defense)
	var attack := C.instance(3, CardCatalog.basic_attack)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.PIERCE, [defense, attack], [BLUE, RED], {"barrier": 40})
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])

	C.play(battle, defense, [BLUE])
	assert_eq(C.keys_of(battle.hero.pending_effects), ["inscription_pierce"])
	C.play(battle, attack, [RED])

	assert_eq(battle.enemy.hp, S.HP - 4)


func test_pierce_does_not_change_the_inscription_or_enhanced_mana_independent_damage() -> void:
	var attack := C.instance(2, CardCatalog.basic_attack)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.PIERCE, [attack], [BagToken.normal(RED, ManaEnhancement.ATTACK)], {"barrier": 40})
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])

	C.play(battle, attack, [BagToken.normal(RED, ManaEnhancement.ATTACK)])

	# 本体4は貫通。強化マナの独立4は通常ダメージとしてバリアが吸収する。
	assert_eq(battle.enemy.hp, S.HP - 4)


# ---- 牽制 ----

func test_restrain_reduces_each_enemy_attack_during_the_next_enemy_turn_by_2() -> void:
	var enemy_hand: Array = [S.red1_damage6]
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.RESTRAIN, [], [], {"hand": enemy_hand, "draw_count": 1})
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	assert_eq(C.keys_of(battle.enemy.pending_effects), ["inscription_restrain"], "敵に付く")

	assert_eq(battle.end_turn([] as Array[int]), "")
	C.play(battle, S.red1_damage6, [RED])

	assert_eq(battle.hero.hp, S.HP - (6 - 2))


func test_restrain_expires_at_the_end_of_that_enemy_turn() -> void:
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.RESTRAIN, [], [])
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	assert_eq(battle.end_turn([] as Array[int]), "")
	assert_eq(C.keys_of(battle.enemy.pending_effects), ["inscription_restrain"], "敵ターン中は残る")

	assert_eq(battle.end_turn([] as Array[int]), "")

	assert_eq(battle.enemy.pending_effects.size(), 0)


func test_restrain_does_not_reduce_below_zero_or_affect_the_heros_own_damage() -> void:
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.RESTRAIN, [], [])
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])

	assert_eq(battle.enemy.hp, S.HP - 5, "英雄のダメージは減らない")
	var total := OutgoingTotal.new([] as Array[int], 0, 0, 2)
	assert_eq(total.apply(1), 0)
	assert_eq(total.apply(6), 4)


# ---- 還流 ----

func test_reflux_returns_the_chosen_paid_mana_of_the_next_card() -> void:
	var heavy := C.instance(2, CardCatalog.heavy_blow)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.REFLUX, [heavy], [RED, RED])
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	var ids: Array[int] = [I.nth(battle, RED, 0), I.nth(battle, RED, 1)]

	var request := PlayRequest.new(heavy.key, ids)
	assert_false(battle.can_play(request), "返却するマナの選択が要る")
	var prompts: Array[ChoicePrompt] = battle.choice_prompts(request)
	assert_eq(prompts.size(), 1)
	assert_eq(prompts[0].kind, ChoicePromptKind.RETURN_PAID_MANA)
	assert_eq(prompts[0].pending_key, "inscription_reflux")
	assert_eq(S.ids_of(prompts[0].options), ids, "実際に払ったマナがすべて選択肢")

	assert_true(battle.play(PlayRequest.new(heavy.key, ids, null, [] as Array[int], {"inscription_reflux": ids[1]})).is_ok())

	assert_eq(S.ids_of(battle.hero.available_mana), [ids[1]])
	assert_eq(battle.hero.pending_effects.size(), 0, "次のカード1枚で消費")


func test_reflux_rejects_a_mana_that_was_not_paid_and_keeps_the_returned_mana_properties() -> void:
	var attack := C.instance(2, CardCatalog.basic_attack)
	var f: Dictionary = _fire_on_slash(InscriptionCatalog.REFLUX, [attack], [RED, BLUE], {}, {"carried": [RED, RED]})
	var battle: Battle = f["battle"]
	C.play(battle, f["slash"], [RED])
	var paid_id: int = I.nth(battle, RED, 0)
	var blue: int = I.nth(battle, BLUE)
	var before: String = S.snapshot(battle)

	assert_false(battle.can_play(PlayRequest.new(attack.key, [paid_id] as Array[int], null, [] as Array[int], {"inscription_reflux": blue})))
	assert_false(battle.can_play(PlayRequest.new(attack.key, [paid_id] as Array[int], null, [] as Array[int], {"inscription_reflux": "x"})))
	assert_eq(S.snapshot(battle), before)

	assert_true(battle.play(PlayRequest.new(attack.key, [paid_id] as Array[int], null, [] as Array[int], {"inscription_reflux": paid_id})).is_ok())
	var returned: Mana = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.id == paid_id)[0]
	assert_true(returned.is_carried, "持ち越しの資格を保つ")


func _reflux_and_ignite_battle() -> Dictionary:
	# 連奏（3カード目）で還流を付ける。3枚目の点火が返却を付けるので、4枚目の重撃（赤2）に点火と還流の両方が付く。
	var attack := C.instance(2, CardCatalog.basic_attack)
	var defense := C.instance(3, CardCatalog.basic_defense)
	var ignite := C.instance(5, CardCatalog.ignite)
	var heavy := C.instance(6, CardCatalog.heavy_blow)
	var battle: Battle = I.versus(InscriptionCatalog.ENSEMBLE, InscriptionCatalog.REFLUX, [attack, defense, ignite, heavy], [RED, BLUE, YELLOW, RED, RED])
	C.play(battle, attack, [RED])
	C.play(battle, defense, [BLUE])
	C.play(battle, ignite, [YELLOW])
	assert_eq(C.keys_of(battle.hero.pending_effects), ["ignite", "inscription_reflux"])
	return {"battle": battle, "heavy": heavy}


func test_reflux_and_ignite_return_different_mana_both() -> void:
	var f: Dictionary = _reflux_and_ignite_battle()
	var battle: Battle = f["battle"]
	var heavy: CardInstance = f["heavy"]
	var ids: Array[int] = [I.nth(battle, RED, 0), I.nth(battle, RED, 1)]

	assert_true(battle.play(PlayRequest.new(heavy.key, ids, null, [] as Array[int], {"ignite": ids[0], "inscription_reflux": ids[1]})).is_ok())

	assert_eq(S.ids_of(battle.hero.available_mana), ids)


func test_reflux_and_ignite_do_not_return_the_same_mana_twice() -> void:
	var f: Dictionary = _reflux_and_ignite_battle()
	var battle: Battle = f["battle"]
	var heavy: CardInstance = f["heavy"]
	var ids: Array[int] = [I.nth(battle, RED, 0), I.nth(battle, RED, 1)]

	assert_true(battle.play(PlayRequest.new(heavy.key, ids, null, [] as Array[int], {"ignite": ids[0], "inscription_reflux": ids[0]})).is_ok())

	assert_eq(S.ids_of(battle.hero.available_mana), [ids[0]], "同じ個体は1個しか戻らない")
