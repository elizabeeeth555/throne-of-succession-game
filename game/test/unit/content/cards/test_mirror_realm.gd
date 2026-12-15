extends GutTest
## 鏡界（青2・防御。直後の敵ターン最初の直接攻撃を完全無効、最大15保存、次自ターン最初の攻撃カードのダメージへ加算。特殊強化は保存上限の撤廃）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

var _strike: EnemyAction
var _big_strike: EnemyAction
var _independent_blast: EnemyAction


func before_each() -> void:
	_strike = EnemyAction.create("test_enemy.strike", CardKind.ATTACK, [CostSlot.ANY] as Array[int], FixedEffect.create(Upgradable.new(6, 6)))
	_big_strike = EnemyAction.create("test_enemy.big_strike", CardKind.ATTACK, [CostSlot.ANY] as Array[int], FixedEffect.create(Upgradable.new(20, 20)))
	_independent_blast = EnemyAction.create("test_enemy.independent_blast", CardKind.ATTACK, [CostSlot.ANY] as Array[int],
		S.ActionEffect.new(func(context: EffectContext) -> void: context.deal_damage(6, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)))


func _enemy_play(battle: Battle, action: EnemyAction) -> void:
	battle.play(PlayRequest.new(action.key, [battle.enemy.available_mana[0].id] as Array[int]))


## 英雄が手札と使えるマナで自ターンの途中から始め、敵は固有行動を3回まで使える（draw_count 3）。
func _turn(hand: Array, available: Array) -> Battle:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hand": C.fill_hand(hand), "available": available, "draw_count": maxi(S.DRAW_COUNT, available.size())})
	builder.enemy = Builder.CombatantState.new({"hand": [_strike, _big_strike, _independent_blast], "draw_count": 3, "max_pool_size": 0})
	builder.random = S.ScriptedRandom.new()
	return builder.build()


func test_it_attaches_the_first_stage_and_gains_no_barrier() -> void:
	for case in [[false, 15], [true, -1]]:
		var mirror := C.instance(1, CardCatalog.mirror_realm, case[0])
		var battle: Battle = _turn([mirror], [ManaColor.BLUE, ManaColor.BLUE])

		C.play(battle, mirror, [ManaColor.BLUE, ManaColor.BLUE])

		assert_eq(battle.hero.barrier, 0)
		assert_eq(C.keys_of(battle.hero.pending_effects), ["mirror_realm"])
		assert_eq(battle.hero.pending_effects[0].expiry(), PendingEffectExpiry.OWNER_NEXT_TURN_START)
		assert_eq((battle.hero.pending_effects[0] as MirrorRealmPending).cap, case[1])


func test_a_nullified_attack_leaves_the_barrier_and_hp_and_saves_min_of_the_amount_and_15() -> void:
	var mirror := C.instance(1, CardCatalog.mirror_realm)
	var ward := C.instance(2, CardCatalog.ward)
	var battle: Battle = _turn([mirror, ward], [ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE])
	C.play(battle, ward, [ManaColor.BLUE])
	C.play(battle, mirror, [ManaColor.BLUE, ManaColor.BLUE])
	battle.end_turn([])

	_enemy_play(battle, _big_strike)

	assert_eq([battle.hero.hp, battle.hero.barrier], [S.HP, 4])
	assert_eq(C.keys_of(battle.hero.pending_effects), ["mirror_saved"])
	assert_eq((battle.hero.pending_effects[0] as MirrorSavedPending).saved, 15)
	# 最初の直接攻撃だけ。2回目は通常どおり受ける。
	_enemy_play(battle, _strike)
	assert_eq([battle.hero.hp, battle.hero.barrier], [S.HP - 2, 0])


func test_an_attack_below_the_cap_saves_its_own_amount_and_the_upgraded_version_has_no_cap() -> void:
	for case in [[false, 20, 15], [false, 6, 6], [true, 20, 20]]:
		var mirror := C.instance(1, CardCatalog.mirror_realm, case[0])
		var battle: Battle = _turn([mirror], [ManaColor.BLUE, ManaColor.BLUE])
		C.play(battle, mirror, [ManaColor.BLUE, ManaColor.BLUE])
		battle.end_turn([])

		_enemy_play(battle, _big_strike if case[1] == 20 else _strike)

		assert_eq((battle.hero.pending_effects[0] as MirrorSavedPending).saved, case[2], str(case))


func test_the_saved_amount_is_added_to_the_first_attack_cards_damage_of_the_next_own_turn() -> void:
	var mirror := C.instance(1, CardCatalog.mirror_realm)
	var battle: Battle = _turn([mirror], [ManaColor.BLUE, ManaColor.BLUE])
	C.play(battle, mirror, [ManaColor.BLUE, ManaColor.BLUE])
	battle.end_turn([])
	_enemy_play(battle, _big_strike)
	battle.end_turn([])

	var slash: Playable = battle.hero.playables[1]
	var second: Playable = battle.hero.playables[2]
	C.play(battle, slash, [ManaColor.RED])
	assert_eq(battle.enemy.hp, S.HP - 5 - 15)
	assert_eq(battle.hero.pending_effects.size(), 0)
	C.play(battle, second, [ManaColor.RED])
	assert_eq(battle.enemy.hp, S.HP - 5 - 15 - 5)


func test_the_saved_amount_waits_through_non_attack_cards_and_expires_at_the_end_of_the_next_own_turn() -> void:
	var mirror := C.instance(1, CardCatalog.mirror_realm)
	var battle: Battle = _turn([mirror], [ManaColor.BLUE, ManaColor.BLUE])
	C.play(battle, mirror, [ManaColor.BLUE, ManaColor.BLUE])
	battle.end_turn([])
	_enemy_play(battle, _strike)
	battle.end_turn([])
	assert_eq(C.keys_of(battle.hero.pending_effects), ["mirror_saved"])

	battle.end_turn([])

	assert_eq(battle.hero.pending_effects.size(), 0)


func test_independent_damage_is_not_nullified_and_the_first_stage_keeps_waiting() -> void:
	var mirror := C.instance(1, CardCatalog.mirror_realm)
	var battle: Battle = _turn([mirror], [ManaColor.BLUE, ManaColor.BLUE])
	C.play(battle, mirror, [ManaColor.BLUE, ManaColor.BLUE])
	battle.end_turn([])

	_enemy_play(battle, _independent_blast)

	assert_eq(battle.hero.hp, S.HP - 6)
	assert_eq(C.keys_of(battle.hero.pending_effects), ["mirror_realm"])


func test_a_nullified_attack_triggers_neither_the_parry_extra_draw_nor_the_intercept_counter() -> void:
	var parry := C.instance(1, CardCatalog.parry)
	var intercept := C.instance(2, CardCatalog.intercept)
	var mirror := C.instance(3, CardCatalog.mirror_realm)
	var battle: Battle = _turn([parry, intercept, mirror], [ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE, ManaColor.RED])
	C.play(battle, parry, [ManaColor.BLUE])
	C.play(battle, intercept, [ManaColor.BLUE, ManaColor.RED])
	C.play(battle, mirror, [ManaColor.BLUE, ManaColor.BLUE])
	battle.end_turn([])

	_enemy_play(battle, _strike)

	assert_eq(battle.hero.barrier, 3 + 5)
	assert_eq(battle.enemy.hp, S.HP)
	assert_false(battle.hero.has_pending_effect("parry_extra_draw"))


func test_without_a_direct_attack_the_first_stage_expires_at_the_start_of_the_next_own_turn() -> void:
	var mirror := C.instance(1, CardCatalog.mirror_realm)
	var battle: Battle = _turn([mirror], [ManaColor.BLUE, ManaColor.BLUE])
	C.play(battle, mirror, [ManaColor.BLUE, ManaColor.BLUE])
	battle.end_turn([])
	battle.end_turn([])

	assert_eq(battle.hero.pending_effects.size(), 0)


func test_a_nullified_damage_is_recorded_in_the_result() -> void:
	var mirror := C.instance(1, CardCatalog.mirror_realm)
	var battle: Battle = _turn([mirror], [ManaColor.BLUE, ManaColor.BLUE])
	C.play(battle, mirror, [ManaColor.BLUE, ManaColor.BLUE])
	battle.end_turn([])
	var results: Array[DamageResult] = []
	battle.damage_taken.connect(func(_context: DamageContext, result: DamageResult, _target: int) -> void: results.append(result))

	_enemy_play(battle, _strike)

	assert_eq(results.size(), 1)
	assert_eq(results[0].nullified, 6)
	assert_eq([results[0].barrier_damage, results[0].hp_damage], [0, 0])
