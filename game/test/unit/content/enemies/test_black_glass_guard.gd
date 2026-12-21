extends GutTest
## 黒玻璃の近衛（エリート）の値・固有行動・特性「反照の鎧」（SPEC M4-ENEMY-002）。期待値はSPECの文から独立に書く。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")
const T = preload("res://test/unit/content/content_test_support.gd")

const R = ManaColor.RED
const B = ManaColor.BLUE

var _guard: EnemyDefinition = EnemyCatalog.black_glass_guard
var _hand: Array[Playable] = []


func before_each() -> void:
	# 英雄の手札：斬撃（ID1）・重撃（ID2）・結界（ID3）・斬撃（ID4）、残りは斬撃。
	_hand = C.fill_hand([
		C.instance(1, CardCatalog.slash), C.instance(2, CardCatalog.heavy_blow), C.instance(3, CardCatalog.ward), C.instance(4, CardCatalog.slash)])


## 英雄の自ターンの途中。近衛は鎧（待機効果）つきで、英雄のHPは100。enemy_overrides で近衛の状態を上書きする。
func _hero_turn(available: Array, enemy_overrides: Dictionary = {}, enemy_bag_contents: Variant = null) -> Battle:
	var setup: CombatantSetup = _guard.setup
	var enemy_state := {
		"hp": setup.hp,
		"hand": setup.playables,
		"traits": setup.traits,
		"draw_count": setup.draw_count,
		"max_pool_size": setup.max_pool_size,
		"bag_composition": setup.bag_composition,
		"bag_contents": enemy_bag_contents,
		"reveal_bag_sequence": true,
		"pending_effects": [ReflectiveArmorPending.new()],
	}
	enemy_state.merge(enemy_overrides, true)
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hp": 100, "hand": _hand, "available": available, "draw_count": maxi(3, available.size())})
	builder.enemy = Builder.CombatantState.new(enemy_state)
	return builder.build()


func _card(id: int) -> Playable:
	for card in _hand:
		if card.key == id:
			return card
	return null


func _reflection(battle: Battle) -> ReflectionPending:
	return battle.enemy.find_pending_effect(PendingEffectKeys.REFLECTION) as ReflectionPending


## 敵の行動の選び方が使うものがなくなるまで使う。
func _enemy_acts(battle: Battle) -> void:
	for i in 10:
		var request: PlayRequest = _guard.strategy.choose_next_play(battle)
		if request == null:
			return
		assert_true(battle.play(request).is_ok())


func test_the_values_follow_the_spec() -> void:
	var setup: CombatantSetup = _guard.setup
	var bag: Array = setup.bag_composition.duplicate()
	bag.sort()

	assert_eq(_guard.name, "黒玻璃の近衛")
	assert_eq(setup.hp, 48)
	assert_eq(bag, [R, R, B, B])
	assert_eq(setup.draw_count, 2)
	assert_eq(setup.max_pool_size, 0)
	assert_true(setup.reveal_bag_sequence)
	assert_eq(setup.traits.size(), 1)
	assert_true(setup.traits[0] is ReflectiveArmorTrait)
	assert_eq(setup.playables.size(), 2)


func test_the_actions_are_red_7_damage_and_blue_barrier_3() -> void:
	var battle: Battle = T.enemy_turn(_guard, [R, B], 100)

	var strike: Playable = battle.enemy.playables[0]
	var guard: Playable = battle.enemy.playables[1]
	assert_eq(strike.cost, [CostSlot.RED])
	assert_eq(guard.cost, [CostSlot.BLUE])
	C.play(battle, strike, [R])
	C.play(battle, guard, [B])

	assert_eq(battle.hero.hp, 93)
	assert_eq(battle.enemy.barrier, 3)


func test_the_battle_start_gives_the_guard_its_armor_and_the_hero_nothing() -> void:
	var battle := Battle.start(T.hero_setup(CardStyle.POWER), _guard.setup, DeterministicRandom.from_seed(1))

	assert_eq(battle.enemy.pending_effects.size(), 1)
	assert_true(battle.enemy.pending_effects[0] is ReflectiveArmorPending)
	assert_eq(battle.enemy.pending_effects[0].expiry(), PendingEffectExpiry.NEVER)
	assert_eq(battle.hero.pending_effects.size(), 0)
	assert_eq(battle.enemy.barrier, 0)


func test_the_first_attack_card_of_the_hero_turn_deals_no_damage_to_the_barrier_or_hp() -> void:
	var battle: Battle = _hero_turn([R, R], {"barrier": 10})

	var outcome: PlayOutcome = C.play(battle, _card(1), [R])

	assert_true(outcome.is_ok())
	assert_eq(battle.enemy.hp, 48)
	assert_eq(battle.enemy.barrier, 10)
	assert_eq(battle.hero.turn_record.plays[0].body_damage[0].nullified, 5)


func test_the_second_attack_card_is_not_nullified() -> void:
	var battle: Battle = _hero_turn([R, R, R])

	C.play(battle, _card(1), [R])
	C.play(battle, _card(100), [R])

	assert_eq(battle.enemy.hp, 48 - 5)


func test_a_defense_card_before_the_attack_does_not_use_up_the_first_attack() -> void:
	var battle: Battle = _hero_turn([B, R])

	C.play(battle, _card(3), [B])
	C.play(battle, _card(1), [R])

	assert_eq(battle.enemy.hp, 48)
	assert_not_null(_reflection(battle))


func test_the_nullified_amount_is_after_multipliers_and_before_the_barrier() -> void:
	# 重撃11：バリア5があっても、バリア軽減の前の11を無効にした量として数える。
	var battle: Battle = _hero_turn([R, R], {"barrier": 5})

	C.play(battle, _card(2), [R, R])

	assert_eq(battle.enemy.barrier, 5)
	assert_eq(_reflection(battle).nullified_total, 11)


func test_the_reflection_is_half_the_nullified_total_rounded_up_with_a_cap_of_6() -> void:
	# 無効にした合計 → 反照 → 加算（反照×3）
	for case in [[1, 1, 3], [2, 1, 3], [5, 3, 9], [11, 6, 18], [12, 6, 18], [13, 6, 18], [100, 6, 18]]:
		var reflection := ReflectionPending.new(case[0])

		assert_eq(reflection.reflection(), case[1], "合計%d" % case[0])
		assert_eq(reflection.bonus(), case[2], "合計%d" % case[0])


func test_the_reflection_adds_three_times_to_the_first_attack_of_the_next_enemy_turn_only_once() -> void:
	var battle: Battle = _hero_turn([R], {}, [R, R, B, B])
	C.play(battle, _card(1), [R])
	assert_eq(_reflection(battle).reflection(), 3)

	battle.end_turn([])
	assert_eq(battle.active_side, Side.ENEMY)
	_enemy_acts(battle)

	# 赤2個：1回目は7＋反照3×3＝16、2回目は加算なしの7。
	assert_eq(battle.hero.hp, 100 - 16 - 7)
	assert_null(_reflection(battle))


func test_the_reflection_does_not_add_to_barrier() -> void:
	var battle: Battle = _hero_turn([R], {}, [B, R, B, R])
	C.play(battle, _card(1), [R])
	battle.end_turn([])

	# 青（バリア3）→赤（7＋9）。バリアには加算されず、最初の攻撃に乗る。
	_enemy_acts(battle)

	assert_eq(battle.enemy.barrier, 3)
	assert_eq(battle.hero.hp, 100 - 16)


func test_the_reflection_expires_when_the_enemy_does_not_attack() -> void:
	var battle: Battle = _hero_turn([R], {}, [B, B, R, R])
	C.play(battle, _card(1), [R])
	assert_not_null(_reflection(battle))

	battle.end_turn([])
	_enemy_acts(battle)
	assert_eq(battle.hero.hp, 100)
	battle.end_turn([])

	assert_eq(battle.active_side, Side.HERO)
	assert_null(_reflection(battle))
	assert_eq(battle.enemy.barrier, 6)


func test_the_armor_works_again_on_the_next_hero_turn() -> void:
	var battle: Battle = _hero_turn([R], {}, [B, B, R, R])
	C.play(battle, _card(1), [R])
	battle.end_turn([])
	_enemy_acts(battle)
	battle.end_turn([])
	# 英雄の次の自ターン：使えるマナを用意する（袋の抽選は戦闘の乱数の都合なので、直接使えるマナを足す）。
	battle.hero.add_drawn_mana(Mana.new(900, R, false))
	var hp_before: int = battle.enemy.hp

	battle.play(PlayRequest.new(_card(4).key, [900]))

	assert_eq(battle.enemy.hp, hp_before)
	assert_eq(_reflection(battle).nullified_total, 5)


func test_independent_damage_is_not_nullified() -> void:
	var battle: Battle = _hero_turn([R])
	var context := DamageContext.create(Side.HERO, null, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)

	var result: DamageResult = battle.apply_damage(Side.ENEMY, 5, context)

	assert_eq(result.nullified, 0)
	assert_eq(battle.enemy.hp, 43)
	assert_null(_reflection(battle))


func test_damage_from_an_attack_card_is_all_nullified_across_several_hits() -> void:
	# 全直接ダメージを無効化し、合計から反照を作る（1枚のカードが2回直接ダメージを与える場合）。
	var created: Dictionary = S.create_with_effect(S.ActionEffect.new(func(context: EffectContext) -> void:
		context.deal_damage(3, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
		context.deal_damage(4, DamageOrigin.DIRECT, DamageMitigation.NORMAL)),
		Builder.CombatantState.new({"hp": 48, "pending_effects": [ReflectiveArmorPending.new()]}))
	var battle: Battle = created["battle"]

	S.play_scripted(battle, created["card"])

	assert_eq(battle.enemy.hp, 48)
	assert_eq(_reflection(battle).nullified_total, 7)
	assert_eq(_reflection(battle).reflection(), 4)


func test_a_battle_against_the_guard_ends_in_a_decision_and_the_armor_and_reflection_appear() -> void:
	var reflected: bool = false
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		for seed_value in range(1, 11):
			var battle := Battle.start(T.hero_setup(style), _guard.setup, DeterministicRandom.from_seed(seed_value))
			var step: int = 0
			while step < T.MAX_STEPS and not battle.is_over():
				step += 1
				if battle.active_side == Side.HERO:
					T.hero_step(battle)
					reflected = reflected or _reflection(battle) != null
					continue
				var request: PlayRequest = _guard.strategy.choose_next_play(battle)
				if request != null:
					assert_true(battle.play(request).is_ok())
				else:
					assert_eq(battle.end_turn(_guard.strategy.choose_pool_saves(battle)), "")
			assert_true(battle.is_over(), "style %d seed %d" % [style, seed_value])

	assert_true(reflected)
