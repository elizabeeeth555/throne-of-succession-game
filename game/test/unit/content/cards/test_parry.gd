extends GutTest
## 受け流し（バリア3→5、直後の敵ターンの直接攻撃を1以上吸収したら次自ターン追加抽選1。固有攻撃含む、爆弾等除外）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

var _strike: EnemyAction
## 独立・通常の6ダメージを与える固有行動（直接攻撃ではない）。
var _independent_blast: EnemyAction


func before_each() -> void:
	_strike = EnemyAction.create("test_enemy.strike", CardKind.ATTACK, [CostSlot.ANY] as Array[int], FixedEffect.create(Upgradable.new(6, 6)))
	_independent_blast = EnemyAction.create("test_enemy.independent_blast", CardKind.ATTACK, [CostSlot.ANY] as Array[int],
		S.ActionEffect.new(func(context: EffectContext) -> void: context.deal_damage(6, DamageOrigin.INDEPENDENT, DamageMitigation.NORMAL)))


func _drawn_this_turn(combatant: Combatant) -> int:
	return combatant.available_mana.filter(func(m: Mana) -> bool: return not m.is_carried).size()


func _enemy_play(battle: Battle, action: EnemyAction) -> void:
	battle.play(PlayRequest.new(action.key, [battle.enemy.available_mana[0].id] as Array[int]))


func test_it_gains_barrier_and_attaches_a_watch_of_the_next_opponent_turn() -> void:
	for case in [[false, 3], [true, 5]]:
		var parry := C.instance(1, CardCatalog.parry, case[0])
		var battle: Battle = C.hero_turn([parry], [ManaColor.BLUE])

		C.play(battle, parry, [ManaColor.BLUE])

		assert_eq(battle.hero.barrier, case[1])
		assert_eq(battle.hero.pending_effects.size(), 1)
		assert_eq(battle.hero.pending_effects[0].key(), "parry_watch")
		assert_eq(battle.hero.pending_effects[0].expiry(), PendingEffectExpiry.NEXT_OPPONENT_TURN_END)


func test_absorbing_a_unique_attack_of_one_or_more_draws_one_extra_after_the_normal_draw_of_the_next_own_turn() -> void:
	var parry := C.instance(1, CardCatalog.parry)
	var random := S.ScriptedRandom.new()
	var battle: Battle = C.hero_turn([parry], [ManaColor.BLUE], [_strike], S.HP, random)
	C.play(battle, parry, [ManaColor.BLUE])
	battle.end_turn([])

	_enemy_play(battle, _strike)

	# バリア3が6のうち3を吸収した。監視は2段目（追加抽選の権利）に引き継ぐ。
	assert_eq(battle.hero.hp, S.HP - 3)
	assert_eq(C.keys_of(battle.hero.pending_effects), ["parry_extra_draw"])

	var calls_before: int = random.calls
	battle.end_turn([])

	assert_eq(random.calls - calls_before, S.DRAW_COUNT + 1)
	assert_eq(_drawn_this_turn(battle.hero), S.DRAW_COUNT + 1)
	assert_eq(battle.hero.pending_effects.size(), 0)

	# 追加で引いたマナも当ターン抽選と同じ扱いで保存できる。
	var extra: Mana = battle.hero.available_mana[battle.hero.available_mana.size() - 1]
	battle.end_turn([extra.id] as Array[int])
	assert_eq(S.ids_of(battle.hero.pool), [extra.id])


# 直接攻撃はカードの種類を問わない（攻撃カードを条件にするのは戦火・近衛だけ）。補助カードの直接ダメージにも反応する。
func test_absorbing_the_direct_damage_of_a_support_card_branch_art_also_draws_one_extra() -> void:
	var parry := C.instance(1, CardCatalog.parry)
	var branch := C.instance(2, CardCatalog.branch_art)
	var hero_hand: Array[Playable] = [parry]
	var enemy_hand: Array[Playable] = [branch]
	for i in range(10, 10 + S.HAND_SIZE - 1):
		hero_hand.append(C.instance(i, CardCatalog.basic_defense))
		enemy_hand.append(C.instance(i + 10, CardCatalog.slash))
	var random := S.ScriptedRandom.new()
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hand": hero_hand, "available": [ManaColor.BLUE]})
	# 常に0を返す乱数なので、敵は袋の先頭から黄・赤・黄を引く。
	builder.enemy = Builder.CombatantState.new({"hand": enemy_hand, "bag_composition": [ManaColor.YELLOW, ManaColor.RED, ManaColor.YELLOW]})
	builder.random = random
	var battle: Battle = builder.build()
	C.play(battle, parry, [ManaColor.BLUE])
	battle.end_turn([])

	assert_eq(branch.kind, CardKind.SUPPORT)
	C.play(battle, branch, [ManaColor.YELLOW, ManaColor.RED])

	# 分岐術（任意枠が赤）は8ダメージ。受け流しのバリア3が3を吸収し、5がHPへ。監視は追加抽選の権利に引き継ぐ。
	assert_eq(battle.hero.hp, S.HP - 5)
	assert_eq(C.keys_of(battle.hero.pending_effects), ["parry_extra_draw"])

	var calls_before: int = random.calls
	battle.end_turn([])

	assert_eq(random.calls - calls_before, S.DRAW_COUNT + 1)
	assert_eq(_drawn_this_turn(battle.hero), S.DRAW_COUNT + 1)
	assert_eq(battle.hero.pending_effects.size(), 0)


## 英雄が監視を持ち、指定したバリアで敵の自ターンの途中（使えるマナは赤1）から始める。
func _sentry_turn_against_watch(hero_barrier: int) -> Battle:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"barrier": hero_barrier, "pending_effects": [ParryWatchPending.new()]})
	builder.enemy = Builder.CombatantState.new({"hand": [_strike, _independent_blast], "draw_count": 1, "max_pool_size": 0, "available": [ManaColor.RED]})
	builder.active_side = Side.ENEMY
	return builder.build()


func test_when_the_absorbed_amount_is_zero_no_extra_is_drawn() -> void:
	var battle := _sentry_turn_against_watch(0)

	_enemy_play(battle, _strike)
	battle.end_turn([])

	assert_eq(_drawn_this_turn(battle.hero), S.DRAW_COUNT)


func test_absorbing_independent_damage_that_is_not_a_direct_attack_draws_no_extra() -> void:
	var battle := _sentry_turn_against_watch(3)

	_enemy_play(battle, _independent_blast)
	assert_eq(battle.hero.barrier, 0)
	battle.end_turn([])

	assert_eq(_drawn_this_turn(battle.hero), S.DRAW_COUNT)


func test_absorbing_direct_damage_that_does_not_come_from_a_playable_draws_no_extra() -> void:
	var battle := _sentry_turn_against_watch(3)

	battle.apply_damage(Side.HERO, 6, DamageContext.create(Side.ENEMY, null, DamageOrigin.DIRECT, DamageMitigation.NORMAL, 0))
	assert_eq(battle.hero.barrier, 0)
	battle.end_turn([])

	assert_eq(_drawn_this_turn(battle.hero), S.DRAW_COUNT)


func test_without_a_direct_attack_in_the_opponent_turn_the_watch_disappears_at_its_end_and_no_extra_is_drawn() -> void:
	var battle := _sentry_turn_against_watch(3)

	battle.end_turn([])

	assert_eq(battle.hero.pending_effects.size(), 0)
	assert_eq(_drawn_this_turn(battle.hero), S.DRAW_COUNT)


func test_a_second_parry_can_be_used_while_the_watch_remains_and_only_gains_barrier() -> void:
	var first := C.instance(1, CardCatalog.parry)
	var second := C.instance(2, CardCatalog.parry, true)
	var battle: Battle = C.hero_turn([first, second], [ManaColor.BLUE, ManaColor.BLUE])
	C.play(battle, first, [ManaColor.BLUE])
	assert_eq(battle.hero.pending_effects.size(), 1)
	var watch: PendingEffect = battle.hero.pending_effects[0]

	assert_true(C.can_play(battle, second, [ManaColor.BLUE]))
	C.play(battle, second, [ManaColor.BLUE])

	assert_eq(battle.hero.barrier, 3 + 5)
	assert_eq(battle.hero.pending_effects.size(), 1)
	assert_same(battle.hero.pending_effects[0], watch)


func test_when_only_the_extra_draw_right_remains_parry_also_attaches_the_watch() -> void:
	var parry := C.instance(1, CardCatalog.parry)
	var hand: Array[Playable] = [parry]
	for i in range(10, 10 + S.HAND_SIZE - 1):
		hand.append(C.instance(i, CardCatalog.slash))
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hand": hand, "available": [ManaColor.BLUE], "pending_effects": [ParryExtraDrawPending.new()]})
	var battle: Battle = builder.build()

	C.play(battle, parry, [ManaColor.BLUE])

	assert_eq(C.keys_of(battle.hero.pending_effects), ["parry_extra_draw", "parry_watch"])


func test_it_is_declared_as_a_card_with_an_immediate_effect_that_declares_the_watch() -> void:
	var effect: CardEffect = CardCatalog.parry.effect

	assert_true(effect.declares_pending_effect())
	assert_eq(effect.pending_effect_key(), "parry_watch")
	assert_true(effect.has_immediate_effect())


func test_a_barrier_that_is_not_positive_is_refused() -> void:
	assert_null(ParryEffect.create(Upgradable.new(0, 5)))
	assert_null(ParryEffect.create(Upgradable.new(3, 0)))
	assert_push_error_count(2)
