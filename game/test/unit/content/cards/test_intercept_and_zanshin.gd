extends GutTest
## 迎撃（バリア5→7、吸収分を敵バリア無視で反撃、累計上限8→9）と残心（迎撃待機中のみ、残反撃量を次自ターン最初の正の直接ダメージへ加算）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

var _strike: EnemyAction
var _guard: EnemyAction
## 独立・通常の6ダメージを与える固有行動（直接攻撃ではない）。
var _independent_blast: EnemyAction


func before_each() -> void:
	_strike = EnemyAction.create("test_enemy.strike", CardKind.ATTACK, [CostSlot.ANY] as Array[int], FixedEffect.create(Upgradable.new(6, 6)))
	_guard = EnemyAction.create("test_enemy.guard", CardKind.DEFENSE, [CostSlot.ANY] as Array[int], FixedEffect.create(null, Upgradable.new(10, 10)))
	_independent_blast = EnemyAction.create("test_enemy.independent_blast", CardKind.ATTACK, [CostSlot.ANY] as Array[int],
		S.ActionEffect.new(func(context: EffectContext) -> void: context.deal_damage(6, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)))


func _enemy_play(battle: Battle, action: EnemyAction) -> void:
	battle.play(PlayRequest.new(action.key, [battle.enemy.available_mana[0].id] as Array[int]))


## 敵の自ターンの途中（使えるマナは赤3個）。英雄は迎撃の待機効果と指定のバリアを持つ。
func _enemy_turn(hero_barrier: int, intercept: InterceptPending, enemy_hp: int = S.HP) -> Battle:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"barrier": hero_barrier, "pending_effects": [intercept]})
	builder.enemy = Builder.CombatantState.new({"hp": enemy_hp, "hand": [_strike, _guard, _independent_blast], "draw_count": 3, "max_pool_size": 0, "available": [ManaColor.RED, ManaColor.RED, ManaColor.RED]})
	builder.active_side = Side.ENEMY
	return builder.build()


func test_it_gains_barrier_and_attaches_a_counter_until_the_next_own_turn() -> void:
	for case in [[false, 5, 8], [true, 7, 9]]:
		var intercept := C.instance(1, CardCatalog.intercept, case[0])
		var battle: Battle = C.versus([intercept], [ManaColor.BLUE, ManaColor.RED])

		C.play(battle, intercept, [ManaColor.BLUE, ManaColor.RED])

		assert_eq(battle.hero.barrier, case[1])
		assert_eq(C.keys_of(battle.hero.pending_effects), ["intercept"])
		assert_eq(battle.hero.pending_effects[0].expiry(), PendingEffectExpiry.OWNER_NEXT_TURN_START)
		assert_eq((battle.hero.pending_effects[0] as InterceptPending).cap, case[2])


func test_the_absorbed_amount_is_countered_ignoring_the_enemy_barrier() -> void:
	var battle := _enemy_turn(5, InterceptPending.new(8))
	_enemy_play(battle, _guard)

	_enemy_play(battle, _strike)

	# 6のうち5をバリアが吸収し、HPへ1。吸収した5を、敵のバリア10を無視してHPへ反撃する。
	assert_eq([battle.hero.hp, battle.hero.barrier], [S.HP - 1, 0])
	assert_eq([battle.enemy.hp, battle.enemy.barrier], [S.HP - 5, 10])


func test_the_total_counter_is_limited_by_the_cap() -> void:
	var battle := _enemy_turn(20, InterceptPending.new(8))

	_enemy_play(battle, _strike)
	_enemy_play(battle, _strike)
	_enemy_play(battle, _strike)

	# 6＋2で上限の8に達し、3回目は反撃しない。
	assert_eq(battle.enemy.hp, S.HP - 8)
	assert_eq((battle.hero.pending_effects[0] as InterceptPending).remaining(), 0)


func test_it_does_not_counter_what_is_not_a_direct_attack_or_what_is_not_absorbed() -> void:
	var battle := _enemy_turn(10, InterceptPending.new(8))
	_enemy_play(battle, _independent_blast)
	assert_eq(battle.enemy.hp, S.HP)

	var no_barrier := _enemy_turn(0, InterceptPending.new(8))
	_enemy_play(no_barrier, _strike)
	assert_eq(no_barrier.enemy.hp, S.HP)


func test_the_counter_can_end_the_battle_and_expires_at_the_next_own_turn_start() -> void:
	var battle := _enemy_turn(5, InterceptPending.new(8), 3)

	_enemy_play(battle, _strike)

	assert_eq(battle.enemy.hp, 0)
	assert_eq(battle.winner, Side.HERO)

	var expiring := _enemy_turn(0, InterceptPending.new(8))
	expiring.end_turn([])
	assert_eq(expiring.hero.pending_effects.size(), 0)


func test_a_second_intercept_only_gains_barrier_and_keeps_the_same_counter() -> void:
	var first := C.instance(1, CardCatalog.intercept)
	var second := C.instance(2, CardCatalog.intercept, true)
	var battle: Battle = C.versus([first, second], [ManaColor.BLUE, ManaColor.RED, ManaColor.BLUE, ManaColor.RED])
	C.play(battle, first, [ManaColor.BLUE, ManaColor.RED])
	var counter: PendingEffect = battle.hero.pending_effects[0]

	C.play(battle, second, [ManaColor.BLUE, ManaColor.RED])

	assert_eq(battle.hero.barrier, 5 + 7)
	assert_same(battle.hero.pending_effects[0], counter)
	assert_eq((counter as InterceptPending).cap, 8)


# ---- 残心 ----

func test_zanshin_can_be_used_only_while_the_intercept_is_waiting() -> void:
	var zanshin := C.instance(1, CardCatalog.zanshin)
	var intercept := C.instance(2, CardCatalog.intercept)
	var battle: Battle = C.versus([zanshin, intercept], [ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE])

	assert_false(C.can_play(battle, zanshin, [ManaColor.BLUE]))
	C.play(battle, intercept, [ManaColor.BLUE, ManaColor.BLUE])
	assert_true(C.can_play(battle, zanshin, [ManaColor.BLUE]))

	C.play(battle, zanshin, [ManaColor.BLUE])
	assert_eq(C.keys_of(battle.hero.pending_effects), ["intercept", "zanshin"])


func test_zanshin_has_no_immediate_effect_so_a_second_one_cannot_be_used_while_it_waits() -> void:
	var first := C.instance(1, CardCatalog.zanshin)
	var second := C.instance(2, CardCatalog.zanshin)
	var battle: Battle = C.versus([first, second], [ManaColor.BLUE, ManaColor.BLUE], {"pending_effects": [InterceptPending.new(8)]})
	C.play(battle, first, [ManaColor.BLUE])

	assert_false(C.can_play(battle, second, [ManaColor.BLUE]))


func _zanshin_round(upgraded: bool, strikes: int) -> Battle:
	var intercept := C.instance(1, CardCatalog.intercept)
	var zanshin := C.instance(2, CardCatalog.zanshin, upgraded)
	var battle: Battle = C.hero_turn([intercept, zanshin], [ManaColor.BLUE, ManaColor.RED, ManaColor.BLUE], [_strike], S.HP, null, {"draw_count": 3})
	C.play(battle, intercept, [ManaColor.BLUE, ManaColor.RED])
	C.play(battle, zanshin, [ManaColor.BLUE])
	battle.end_turn([])
	for i in strikes:
		_enemy_play(battle, _strike)
	battle.end_turn([])
	return battle


func test_the_remaining_counter_amount_becomes_the_addition_to_the_first_positive_direct_damage_of_the_next_own_turn() -> void:
	# 迎撃のバリア5に6の攻撃：5を反撃し、残りは8－5＝3。
	var battle := _zanshin_round(false, 1)

	assert_eq(C.keys_of(battle.hero.pending_effects), ["zanshin_bonus"])
	assert_eq((battle.hero.pending_effects[0] as ZanshinBonusPending).bonus, 3)
	var slash := battle.hero.playables[2]
	var second_slash := battle.hero.playables[3]
	C.play(battle, slash, [ManaColor.RED])
	assert_eq(battle.enemy.hp, S.HP - 5 - 5 - 3)
	assert_eq(battle.hero.pending_effects.size(), 0)
	C.play(battle, second_slash, [ManaColor.RED])
	assert_eq(battle.enemy.hp, S.HP - 5 - 5 - 3 - 5)


func test_the_upgraded_version_adds_2_more_and_with_no_attack_the_whole_cap_remains() -> void:
	var battle := _zanshin_round(true, 0)

	assert_eq((battle.hero.pending_effects[0] as ZanshinBonusPending).bonus, 8 + 2)


func test_the_addition_expires_at_the_end_of_the_next_own_turn_if_unused() -> void:
	var battle := _zanshin_round(false, 0)
	# 手札のカードは斬撃で埋めてある。ダメージのないカードがないので、使わずにターンを終えて失効を確かめる。
	assert_eq(C.keys_of(battle.hero.pending_effects), ["zanshin_bonus"])

	battle.end_turn([])

	assert_eq(battle.hero.pending_effects.size(), 0)


func test_when_the_intercept_has_no_remaining_counter_no_addition_is_attached() -> void:
	var battle := _enemy_turn(0, InterceptPending.new(8, 8))
	battle.hero.try_add_pending_effect(ZanshinPending.new(0))

	battle.end_turn([])

	assert_eq(battle.hero.pending_effects.size(), 0)
