extends GutTest
## バリアとHP。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")

# 敵は 青・青・赤 を引く（防御を最大2枚使える）。英雄は毎ターン赤だけを引く。
const ENEMY_BAG: Array[int] = [
	ManaColor.BLUE, ManaColor.BLUE, ManaColor.RED,
	ManaColor.RED, ManaColor.RED, ManaColor.RED,
	ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW,
]


## 英雄の手番から始め、敵に防御を guards 枚使わせて英雄の手番に戻す。
func _enemy_with_barrier(guards: int) -> Battle:
	var battle: Battle = S.create([ManaColor.RED], ENEMY_BAG)
	battle.end_turn([])
	var guard_cards: Array[CardInstance] = [S.blue1_barrier6, S.second_blue1_barrier6]
	for i in guards:
		battle.play(PlayRequest.new(guard_cards[i].id, S.ids(battle, [ManaColor.BLUE])))
	battle.end_turn([])
	return battle


# テスト用カードで作れるバリア（0・6・12）と攻撃（6・14）の組合せで、
# バリアなし・ちょうど吸収・一部が残る・超過分がHPへ の4通りを確かめる。
func test_barrier_absorbs_first_and_the_rest_hits_hp(
		params = use_parameters([[0, 6, 34, 0], [1, 6, 40, 0], [2, 6, 40, 6], [1, 14, 32, 0]])) -> void:
	var guards: int = params[0]
	var attack_damage: int = params[1]
	var expected_hp: int = params[2]
	var expected_barrier: int = params[3]
	var battle: Battle = _enemy_with_barrier(guards)
	assert_eq(battle.enemy.barrier, guards * 6)
	var attack: CardInstance = S.red1_damage6 if attack_damage == 6 else S.red2_damage14
	var colors: Array = []
	for slot in attack.cost:
		colors.append(ManaColor.RED)

	battle.play(PlayRequest.new(attack.id, S.ids(battle, colors)))

	assert_eq(battle.enemy.hp, expected_hp)
	assert_eq(battle.enemy.barrier, expected_barrier)


func test_barrier_accumulates_persists_through_opponent_turn_and_expires_at_owners_next_turn_start() -> void:
	var battle: Battle = S.create([ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE])
	var blue: Array[int] = S.ids(battle, [ManaColor.BLUE, ManaColor.BLUE])
	battle.play(PlayRequest.new(S.blue1_barrier6.id, [blue[0]]))
	battle.play(PlayRequest.new(S.second_blue1_barrier6.id, [blue[1]]))
	assert_eq(battle.hero.barrier, 12)

	battle.end_turn([])

	assert_eq(battle.hero.barrier, 12)
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))
	assert_eq(battle.hero.barrier, 6)
	assert_eq(battle.hero.hp, S.HP)
	battle.end_turn([])
	assert_eq(battle.hero.barrier, 0)


func test_opponents_barrier_does_not_expire_at_my_turn_start() -> void:
	var battle: Battle = _enemy_with_barrier(1)

	assert_eq(battle.active_side, Side.HERO)
	assert_eq(battle.enemy.barrier, 6)


# HP0での決着と以後の操作停止（反撃・相打ちはここでは扱わない）。
func test_battle_is_decided_when_hp_reaches_zero_and_further_operations_stop() -> void:
	var battle: Battle = S.create([], [], S.HP, 20)
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))
	assert_false(battle.is_over())
	battle.play(PlayRequest.new(S.red2_damage14.id, S.ids(battle, [ManaColor.RED, ManaColor.RED])))
	assert_eq(battle.enemy.hp, 0)
	assert_eq(battle.winner, Side.HERO)
	assert_true(battle.is_over())
	var before: String = S.snapshot(battle)

	assert_false(battle.can_play(PlayRequest.new(S.blue1_barrier6.id, [])))
	assert_false(battle.play(PlayRequest.new(S.blue1_barrier6.id, [])).is_ok())
	assert_ne(battle.end_turn([]), "")

	assert_eq(S.snapshot(battle), before)


func test_enemy_wins_when_hero_hp_reaches_zero() -> void:
	var battle: Battle = S.create([], [], 6)
	battle.end_turn([])

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.hero.hp, 0)
	assert_eq(battle.winner, Side.ENEMY)


func test_hp_never_goes_below_zero() -> void:
	var battle: Battle = S.create([], [], S.HP, 1)

	battle.play(PlayRequest.new(S.red2_damage14.id, S.ids(battle, [ManaColor.RED, ManaColor.RED])))

	assert_eq(battle.enemy.hp, 0)


func test_fully_absorbed_by_barrier_does_not_end_the_battle_even_at_hp_one() -> void:
	var battle: Battle = S.create([ManaColor.BLUE, ManaColor.BLUE, ManaColor.RED], [], 1)
	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))
	battle.end_turn([])

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.hero.hp, 1)
	assert_false(battle.is_over())
