extends GutTest
## 敵マナ袋の順列の公開（戦闘開始時の全シャッフル済み順列・予約袋・追加抽選）。
## 敵カタログの敵が順列を公開するかの確認は、カタログを持つ content の移植で扱う。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const P = preload("res://test/unit/core/combat/pending_effect_test_support.gd")


## 次回の自ターン開始で追加抽選を1個得る権利を持つ待機効果。
class ExtraDrawPending extends P.TestPending:
	func _init() -> void:
		super("test_extra_draw")

	func scheduled_extra_draws() -> int:
		return 1


func _enemy_setup(bag: Array[int], draw_count: int = S.DRAW_COUNT) -> CombatantSetup:
	return CombatantSetup.new(S.HP, S.hand(), bag, draw_count, S.MAX_POOL_SIZE, [] as Array[CombatantTrait], true)


func _create_seeded(seed_value: int, bag: Array[int] = S.STANDARD_BAG, draw_count: int = S.DRAW_COUNT) -> Battle:
	return Battle.start(S.setup(), _enemy_setup(bag, draw_count), DeterministicRandom.from_seed(seed_value))


## 敵の自ターンの抽選を見て、英雄の自ターンに戻す。引いた当ターン抽選分の色を返す。
func _draw_enemy_turn(battle: Battle) -> Array:
	battle.end_turn([])
	var drawn: Array = []
	for mana in battle.enemy.available_mana:
		if not mana.is_carried:
			drawn.append(mana.color)
	battle.end_turn([])
	return drawn


func _sorted(values: Array) -> Array:
	var copy: Array = values.duplicate()
	copy.sort()
	return copy


func test_the_shuffled_order_of_the_bag_composition_is_fixed_and_revealed_at_the_start() -> void:
	var battle: Battle = _create_seeded(1)

	var sequence: Array[int] = battle.enemy.bag.upcoming_sequence()

	assert_true(battle.enemy.bag.is_sequence_revealed)
	assert_eq(sequence.size(), 9)
	assert_eq(_sorted(sequence), _sorted(S.STANDARD_BAG))
	assert_eq(battle.enemy.bag.remaining_count(), 9)


func test_the_order_can_be_reproduced_from_the_seed() -> void:
	var a: Array[int] = _create_seeded(42).enemy.bag.upcoming_sequence()
	var b: Array[int] = _create_seeded(42).enemy.bag.upcoming_sequence()
	var different: bool = false
	for s in 20:
		if _create_seeded(s).enemy.bag.upcoming_sequence() != a:
			different = true

	assert_eq(a, b)
	assert_true(different)


func test_draws_are_consumed_from_the_front_of_the_revealed_order() -> void:
	var battle: Battle = _create_seeded(7)
	var expected: Array[int] = battle.enemy.bag.upcoming_sequence()

	var first: Array = _draw_enemy_turn(battle)

	assert_eq(first, expected.slice(0, 3))
	assert_eq(battle.enemy.bag.upcoming_sequence().slice(0, 6), expected.slice(3))
	assert_eq(battle.enemy.bag.remaining_count(), 6)


func test_when_the_current_bag_no_longer_suffices_for_the_next_normal_draw_the_reserve_bag_is_generated_and_fully_revealed() -> void:
	var battle: Battle = _create_seeded(3)

	_draw_enemy_turn(battle) # 残り6：まだ足りている
	assert_eq(battle.enemy.bag.upcoming_sequence().size(), 6)
	_draw_enemy_turn(battle) # 残り3：次回の通常抽選にちょうど足りる
	assert_eq(battle.enemy.bag.upcoming_sequence().size(), 3)
	battle.end_turn([]) # 敵の3回目の抽選で残り0 → 予約袋を生成
	var reserve: Array[int] = battle.enemy.bag.upcoming_sequence()

	assert_eq(battle.enemy.bag.remaining_count(), 0)
	assert_eq(reserve.size(), 9)
	assert_eq(_sorted(reserve), _sorted(S.STANDARD_BAG))

	# 切替後は予約袋の先頭から引く（再シャッフルしない）。
	battle.end_turn([])
	battle.end_turn([])
	var next: Array = []
	for mana in battle.enemy.available_mana:
		if not mana.is_carried:
			next.append(mana.color)
	assert_eq(next, reserve.slice(0, 3))
	assert_eq(battle.enemy.bag.upcoming_sequence(), reserve.slice(3))


func test_it_draws_out_the_rest_of_the_current_bag_then_the_shortfall_from_the_front_of_the_reserve() -> void:
	# 構成5個・抽選3：1回目の抽選後に残り2で予約袋を生成し、2回目は残り2＋予約の先頭1個を引く。
	var bag: Array[int] = [ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.BLUE, ManaColor.YELLOW]
	var battle: Battle = _create_seeded(5, bag)
	var current: Array[int] = battle.enemy.bag.upcoming_sequence()

	var first: Array = _draw_enemy_turn(battle)
	var upcoming: Array[int] = battle.enemy.bag.upcoming_sequence()
	assert_eq(first, current.slice(0, 3))
	assert_eq(upcoming.size(), 7) # 現袋の残り2＋予約袋5

	var second: Array = _draw_enemy_turn(battle)

	assert_eq(second, upcoming.slice(0, 3))
	assert_eq(battle.enemy.bag.upcoming_sequence(), upcoming.slice(3))


func test_a_composition_smaller_than_the_draw_count_without_a_reserve_draws_a_new_bag_from_the_refill_composition() -> void:
	var bag: Array[int] = [ManaColor.BLUE]
	var battle: Battle = _create_seeded(9, bag)

	var drawn: Array = _draw_enemy_turn(battle)

	assert_eq(drawn, [ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE])
	assert_false(battle.enemy.bag.upcoming_sequence().is_empty())


func test_an_extra_draw_also_advances_the_same_order() -> void:
	var battle: Battle = _create_seeded(11)
	battle.end_turn([])
	var expected: int = battle.enemy.bag.upcoming_sequence()[0]

	battle.draw_mana(Side.ENEMY)

	assert_eq(battle.enemy.available_mana[-1].color, expected)
	assert_eq(battle.enemy.bag.upcoming_sequence().size(), 5)


func test_the_heros_bag_does_not_reveal_the_order() -> void:
	var battle: Battle = _create_seeded(1)

	assert_false(battle.hero.bag.is_sequence_revealed)
	assert_true(battle.hero.bag.upcoming_sequence().is_empty())


func test_the_heros_draw_is_still_the_conventional_random_pick_unaffected_by_whether_the_order_is_revealed() -> void:
	var random := S.ScriptedRandom.new([8, 3, 0] as Array[int])

	var battle: Battle = S.create([], [], S.HP, S.HP, random)

	assert_eq(S.colors_of(battle.hero.available_mana), [ManaColor.YELLOW, ManaColor.BLUE, ManaColor.RED])


func test_once_an_extra_draw_for_the_next_turn_is_fixed_the_next_draw_count_increases() -> void:
	var pending: Array[PendingEffect] = [ExtraDrawPending.new()]
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"pending_effects": pending})
	var battle: Battle = builder.build()

	assert_eq(battle.enemy.next_turn_draw_count(), S.DRAW_COUNT + 1)
	assert_eq(battle.hero.next_turn_draw_count(), S.DRAW_COUNT)


func test_a_battle_rebuilt_from_the_same_seed_draws_the_same_order_in_the_same_sequence() -> void:
	var original: Battle = _create_seeded(77)
	var rebuilt: Battle = _create_seeded(77)

	for i in 4:
		assert_eq(_draw_enemy_turn(original), _draw_enemy_turn(rebuilt))
		assert_eq(original.enemy.bag.upcoming_sequence(), rebuilt.enemy.bag.upcoming_sequence())


func test_a_forked_battle_can_advance_the_order_and_the_reserve_bag_separately() -> void:
	var battle: Battle = _create_seeded(21)
	_draw_enemy_turn(battle)
	_draw_enemy_turn(battle)
	var before: Array[int] = battle.enemy.bag.upcoming_sequence()
	assert_eq(before.size(), 3)

	var fork: Battle = battle.fork(DeterministicRandom.from_seed(1))
	fork.end_turn([])

	# 写した側だけが敵の抽選で現袋を引き切り、予約袋を生成する。元の戦闘は変わらない。
	assert_eq(battle.enemy.bag.upcoming_sequence(), before)
	assert_eq(fork.enemy.bag.upcoming_sequence().size(), 9)
