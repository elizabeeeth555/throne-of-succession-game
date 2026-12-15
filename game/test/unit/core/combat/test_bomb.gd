extends GutTest
## 爆弾（M4-BAT-003）：抽選時に抽選枠1個を消費して爆発し、通常5（強い爆弾は8）ダメージ。バリアが先に軽減し、カード攻撃ではない。補充で再生成しない。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

const R: int = ManaColor.RED
const B: int = ManaColor.BLUE
const Y: int = ManaColor.YELLOW


func _bomb(strong: bool = false) -> int:
	return BagToken.bombed(R, strong)


func test_a_bomb_drawn_at_the_start_of_the_turn_takes_the_slot_and_explodes_for_5() -> void:
	var bag: Array[int] = [R, _bomb(), B, Y, Y, R]

	var battle: Battle = S.create(bag)

	# 抽選3枠：赤・爆弾・青。爆弾の枠は代わりのマナを引かず、使えるマナは2個。
	assert_eq(S.colors_of(battle.hero.available_mana), [R, B])
	assert_eq(battle.hero.hp, S.HP - 5)
	assert_eq(battle.hero.bag.remaining_count(), 3)
	var events: Array[ManaEvent] = battle.mana_events
	assert_eq(events.size(), 1)
	assert_eq(events[0].kind, ManaEvent.Kind.BOMB_EXPLODED)
	assert_eq(events[0].side, Side.HERO)
	assert_eq(events[0].amount, 5)


func test_a_strong_bomb_explodes_for_8() -> void:
	var battle: Battle = S.create([R, _bomb(true), B, Y] as Array[int])

	assert_eq(battle.hero.hp, S.HP - 8)


func test_the_barrier_absorbs_the_explosion_first() -> void:
	var barrier_extend := C.instance(1, CardCatalog.barrier_extend)
	var battle: Battle = C.versus([barrier_extend], [Y], {"bag_contents": [_bomb(), R, B, Y] as Array[int]})
	C.play(battle, barrier_extend, [Y])
	assert_eq(battle.hero.barrier, 3)

	battle.end_turn([])
	battle.end_turn([])

	# 結界展延で持ち越したバリア3が先に軽減し、残り2がHPへ。
	assert_eq(battle.hero.hp, S.HP - 2)
	assert_eq(battle.hero.barrier, 0)
	var result: DamageResult = battle.mana_events[battle.mana_events.size() - 1].damage
	assert_eq(result.barrier_damage, 3)
	assert_eq(result.hp_damage, 2)


func test_the_old_barrier_is_gone_before_the_draw_so_it_does_not_soften_the_explosion() -> void:
	var ward := C.instance(1, CardCatalog.ward)
	var battle: Battle = C.versus([ward], [B], {"bag_contents": [_bomb(), R, B, Y] as Array[int]})
	C.play(battle, ward, [B])
	assert_eq(battle.hero.barrier, 4)

	battle.end_turn([])
	battle.end_turn([])

	assert_eq(battle.hero.hp, S.HP - 5)


func test_the_explosion_is_not_a_direct_attack_so_intercept_does_not_react() -> void:
	var intercept := C.instance(1, CardCatalog.intercept)
	var battle: Battle = C.versus([intercept], [B, R], {"bag_contents": [_bomb(), R, B, Y] as Array[int]})
	C.play(battle, intercept, [B, R])
	assert_eq(C.keys_of(battle.hero.pending_effects), ["intercept"])

	battle.end_turn([])
	battle.end_turn([])

	# 迎撃は自ターン開始の失効の前なので、爆発の瞬間にはまだ付いている。それでも反撃は起きない。
	assert_eq(battle.hero.hp, S.HP - 5)
	assert_eq(battle.enemy.hp, S.HP)


func test_the_explosion_does_not_trigger_the_parry_extra_draw() -> void:
	var parry := C.instance(1, CardCatalog.parry)
	var battle: Battle = C.versus([parry], [B], {"bag_contents": [_bomb(), R, B, Y, R, B, Y] as Array[int]})
	C.play(battle, parry, [B])
	battle.end_turn([])
	battle.end_turn([])

	assert_eq(battle.hero.hp, S.HP - 5)
	assert_eq(battle.hero.available_mana.size(), 2)


func test_a_refill_never_regenerates_a_bomb() -> void:
	# 補充用構成は通常のマナだけ（爆弾は現在の袋の一時置換）。袋が何度詰め直されても爆弾は戻らない。
	var composition: Array[int] = [R, B, Y, Y]
	var battle: Battle = C.versus([], [R], {"bag_composition": composition, "bag_contents": [_bomb(), R, B, Y] as Array[int]})

	for round_index in 6:
		S.pass_round(battle)

	assert_eq(battle.mana_events.size(), 1)
	assert_eq(battle.hero.bag.refill_composition, composition)
	assert_eq(battle.hero.bag.bomb_count(), 0)


func test_the_explosion_that_decides_the_battle_stops_the_draw() -> void:
	var battle: Battle = S.create([_bomb(), R, B, Y] as Array[int], [] as Array[int], 5)

	assert_eq(battle.winner, Side.ENEMY)
	assert_eq(battle.hero.hp, 0)
	assert_true(battle.hero.available_mana.is_empty())
	assert_eq(battle.hero.bag.remaining_count(), 3)


func test_a_bomb_drawn_by_an_extra_draw_explodes_and_adds_no_mana() -> void:
	var battle: Battle = C.versus([], [R], {"bag_contents": [_bomb(), B] as Array[int]})

	battle.draw_mana(Side.HERO)

	assert_eq(battle.hero.hp, S.HP - 5)
	assert_eq(S.colors_of(battle.hero.available_mana), [R])

	battle.draw_mana(Side.HERO)

	assert_eq(S.colors_of(battle.hero.available_mana), [R, B])


func test_the_enemy_takes_the_explosion_with_the_hero_as_the_source() -> void:
	var battle: Battle = S.create([R, B, Y] as Array[int], [_bomb(), R, B, Y] as Array[int])

	battle.end_turn([])

	assert_eq(battle.enemy.hp, S.HP - 5)
	assert_eq(battle.hero.hp, S.HP)
	assert_eq(S.colors_of(battle.enemy.available_mana), [R, B])
	assert_eq(battle.mana_events[0].side, Side.ENEMY)


func test_a_bomb_in_the_fork_does_not_leak_back_to_the_original() -> void:
	var battle: Battle = S.create([R, B, Y] as Array[int], [_bomb(), R, B, Y] as Array[int])
	var fork: Battle = battle.fork(S.ScriptedRandom.new())

	fork.end_turn([])

	assert_eq(fork.mana_events.size(), 1)
	assert_eq(battle.mana_events.size(), 0)
	assert_eq(battle.enemy.bag.bomb_count(), 1)
