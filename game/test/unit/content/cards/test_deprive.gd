extends GutTest
## 剥奪（黄＋青・攻撃。5→8ダメージ、敵のマナプール1個を選んで破壊、空なら代替バリア4）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


func _battle(pool: Array, upgraded: bool = false, enemy_hp: int = S.HP) -> Array:
	var deprive := C.instance(1, CardCatalog.deprive, upgraded)
	var battle: Battle = C.versus([deprive], [ManaColor.YELLOW, ManaColor.BLUE], {}, {"pool": pool, "hp": enemy_hp})
	return [battle, deprive]


func test_with_an_empty_enemy_pool_it_deals_damage_and_gains_the_substitute_barrier_without_a_choice() -> void:
	for case in [[false, 5], [true, 8]]:
		var set := _battle([], case[0])
		var battle: Battle = set[0]
		var request := PlayRequest.new(set[1].key, S.ids(battle, [ManaColor.YELLOW, ManaColor.BLUE]))

		assert_eq(battle.choice_prompts(request).size(), 0)
		assert_true(battle.play(request).is_ok())

		assert_eq(battle.enemy.hp, S.HP - case[1])
		assert_eq(battle.hero.barrier, 4)


func test_the_chosen_pool_mana_is_destroyed_and_no_barrier_is_gained() -> void:
	var set := _battle([ManaColor.RED, ManaColor.BLUE])
	var battle: Battle = set[0]
	var target: Mana = battle.enemy.pool[1]
	var request := PlayRequest.new(set[1].key, S.ids(battle, [ManaColor.YELLOW, ManaColor.BLUE]))

	var prompts: Array[ChoicePrompt] = battle.choice_prompts(request)
	assert_eq(prompts.size(), 1)
	assert_eq(prompts[0].kind, ChoicePromptKind.DESTROY_ENEMY_POOL_MANA)
	assert_eq(S.ids_of(prompts[0].options), S.ids_of(battle.enemy.pool))
	assert_true(battle.play(PlayRequest.new(set[1].key, request.payment, target.id)).is_ok())

	assert_eq(battle.enemy.hp, S.HP - 5)
	assert_eq(battle.hero.barrier, 0)
	assert_eq(battle.enemy.pool.size(), 1)
	assert_eq(battle.enemy.pool[0].color, ManaColor.RED)


func test_a_choice_is_required_when_the_pool_is_not_empty_and_must_be_in_the_pool() -> void:
	var set := _battle([ManaColor.RED])
	var battle: Battle = set[0]
	var payment: Array[int] = S.ids(battle, [ManaColor.YELLOW, ManaColor.BLUE])
	var before: String = S.snapshot(battle)

	assert_false(battle.can_play(PlayRequest.new(set[1].key, payment)))
	assert_true(battle.can_play_before_choosing(PlayRequest.new(set[1].key, payment)))
	assert_false(battle.can_play_before_choosing(PlayRequest.new(set[1].key, payment, 999)))
	assert_false(battle.play(PlayRequest.new(set[1].key, payment)).is_ok())
	assert_false(battle.play(PlayRequest.new(set[1].key, payment, battle.hero.available_mana[0].id)).is_ok())
	assert_eq(S.snapshot(battle), before)


func test_a_choice_is_refused_when_the_pool_is_empty() -> void:
	var set := _battle([])
	var battle: Battle = set[0]

	assert_false(battle.play(PlayRequest.new(set[1].key, S.ids(battle, [ManaColor.YELLOW, ManaColor.BLUE]), 3)).is_ok())


func test_when_the_damage_ends_the_battle_the_pool_is_left_alone() -> void:
	var set := _battle([ManaColor.RED], false, 5)
	var battle: Battle = set[0]

	battle.play(PlayRequest.new(set[1].key, S.ids(battle, [ManaColor.YELLOW, ManaColor.BLUE]), battle.enemy.pool[0].id))

	assert_eq(battle.winner, Side.HERO)
	assert_eq(battle.enemy.pool.size(), 1)


func test_it_is_paid_with_yellow_and_blue() -> void:
	var set := _battle([])
	var battle: Battle = set[0]

	assert_false(battle.can_play(PlayRequest.new(set[1].key, S.ids(battle, [ManaColor.BLUE, ManaColor.YELLOW]))))
	assert_eq(CardCatalog.deprive.cost, [CostSlot.YELLOW, CostSlot.BLUE] as Array[int])
