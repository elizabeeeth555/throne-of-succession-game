extends GutTest
## 結界展延（黄1・防御。バリア3→5、直後の敵ターン終了時の残バリアを次自ターンへ1回持ち越す）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

var _strike: EnemyAction


func before_each() -> void:
	_strike = EnemyAction.create("test_enemy.strike", CardKind.ATTACK, [CostSlot.ANY] as Array[int], FixedEffect.create(Upgradable.new(2, 2)))


func _enemy_play(battle: Battle, action: EnemyAction) -> void:
	battle.play(PlayRequest.new(action.key, [battle.enemy.available_mana[0].id] as Array[int]))


func test_it_gains_barrier_and_attaches_the_carry_over() -> void:
	for case in [[false, 3], [true, 5]]:
		var extend := C.instance(1, CardCatalog.barrier_extend, case[0])
		var battle: Battle = C.versus([extend], [ManaColor.YELLOW])

		C.play(battle, extend, [ManaColor.YELLOW])

		assert_eq(battle.hero.barrier, case[1])
		assert_eq(C.keys_of(battle.hero.pending_effects), ["barrier_carry"])


func test_the_remaining_barrier_at_the_end_of_the_enemy_turn_is_carried_to_the_next_own_turn_once() -> void:
	var extend := C.instance(1, CardCatalog.barrier_extend)
	var battle: Battle = C.hero_turn([extend], [ManaColor.YELLOW], [_strike])
	C.play(battle, extend, [ManaColor.YELLOW])
	battle.end_turn([])
	_enemy_play(battle, _strike)

	battle.end_turn([])

	# 3－2＝1が残り、次の自ターンの開始時のバリアになる。持ち越しは1回だけ。
	assert_eq(battle.hero.barrier, 1)
	assert_eq(battle.hero.pending_effects.size(), 0)
	battle.end_turn([])
	battle.end_turn([])
	assert_eq(battle.hero.barrier, 0)


func test_without_the_card_the_barrier_is_cleared_at_the_next_own_turn() -> void:
	var ward := C.instance(1, CardCatalog.ward)
	var battle: Battle = C.hero_turn([ward], [ManaColor.BLUE], [_strike])
	C.play(battle, ward, [ManaColor.BLUE])
	battle.end_turn([])
	battle.end_turn([])

	assert_eq(battle.hero.barrier, 0)


func test_a_second_one_can_be_used_while_the_carry_over_remains_and_only_gains_barrier() -> void:
	var first := C.instance(1, CardCatalog.barrier_extend)
	var second := C.instance(2, CardCatalog.barrier_extend)
	var battle: Battle = C.versus([first, second], [ManaColor.YELLOW, ManaColor.YELLOW])
	C.play(battle, first, [ManaColor.YELLOW])
	var carry: PendingEffect = battle.hero.pending_effects[0]

	assert_true(C.can_play(battle, second, [ManaColor.YELLOW]))
	C.play(battle, second, [ManaColor.YELLOW])

	assert_eq(battle.hero.barrier, 6)
	assert_same(battle.hero.pending_effects[0], carry)
