extends GutTest
## 爆撃（技・補助、黄＋赤）：敵の現在の袋の、爆弾でない1個を一様ランダムに爆弾へ置換（予約袋は対象外）。爆発は通常5・強化後8。
## 置換対象がない・同時保有上限（2個）では使用不可。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

const R: int = ManaColor.RED
const B: int = ManaColor.BLUE
const Y: int = ManaColor.YELLOW


func _bomb() -> int:
	return BagToken.bombed(R, false)


func _enemy_with(contents: Array[int]) -> Dictionary:
	return {"bag_contents": contents}


# 同じ状態で乱数だけ差し替えた戦闘（途中の状態から作り直す）。
func _with_random(battle: Battle, random: RandomSource) -> Battle:
	return battle.fork(random)


func _play(battle: Battle, card: CardInstance) -> PlayOutcome:
	return C.play(battle, card, [Y, R])


func test_the_card_is_the_spec_support_card_costing_yellow_and_red() -> void:
	assert_eq(CardCatalog.bombard.name, "爆撃")
	assert_eq(CardCatalog.bombard.kind, CardKind.SUPPORT)
	assert_eq(CardCatalog.bombard.style, CardStyle.TECHNIQUE)
	assert_eq(CardCatalog.bombard.cost, [CostSlot.YELLOW, CostSlot.RED] as Array[int])


func test_it_turns_the_chosen_individual_into_a_bomb_keeping_its_position() -> void:
	var card := C.instance(1, CardCatalog.bombard)
	var battle: Battle = C.versus([card], [Y, R], {}, _enemy_with([R, B, Y, R] as Array[int]))

	assert_true(_play(battle, card).is_ok())

	# 乱数が常に0を返すので、置換できる個体（4個）の先頭が爆弾になる。
	var tokens: Array[int] = battle.enemy.bag.tokens()
	assert_eq(tokens.size(), 4)
	assert_true(BagToken.is_bomb(tokens[0]))
	assert_eq(tokens.slice(1), [B, Y, R] as Array[int])
	assert_eq(battle.enemy.bag.remaining_count(), 4)
	# 補充用構成は変わらない（置換は現在の袋だけ）。
	assert_eq(battle.enemy.bag.refill_composition, S.STANDARD_BAG)
	assert_eq(battle.enemy.hp, S.HP)


func test_the_individual_is_chosen_uniformly_among_the_non_bomb_ones() -> void:
	var card := C.instance(1, CardCatalog.bombard)
	var random := S.ScriptedRandom.new([2])
	var battle: Battle = C.versus([card], [Y, R], {}, _enemy_with([_bomb(), R, B, Y] as Array[int]))
	battle = _with_random(battle, random)

	# 敵の袋 [爆弾, 赤, 青, 黄]。爆弾でない個体（3個）だけから選ぶ。
	assert_true(_play(battle, card).is_ok())

	assert_eq(random.last_max_value, 3)
	assert_true(BagToken.is_bomb(battle.enemy.bag.tokens()[3]))
	assert_eq(battle.enemy.bag.bomb_count(), 2)


func test_the_explosion_is_5_and_the_upgraded_bomb_is_8() -> void:
	for case in [[false, 5], [true, 8]]:
		var card := C.instance(1, CardCatalog.bombard, case[0])
		var battle: Battle = C.versus([card], [Y, R], {}, {"bag_contents": [R, B, Y, R, B, Y] as Array[int], "draw_count": 1})
		_play(battle, card)

		battle.end_turn([])

		assert_eq(battle.enemy.hp, S.HP - case[1])
		assert_eq(battle.enemy.available_mana.size(), 0)


func test_it_cannot_be_used_when_the_enemy_holds_two_bombs_already() -> void:
	var card := C.instance(1, CardCatalog.bombard)
	var battle: Battle = C.versus([card], [Y, R], {}, _enemy_with([_bomb(), _bomb(), R, B] as Array[int]))

	assert_false(battle.can_play(PlayRequest.new(card.key, S.ids(battle, [Y, R]))))
	assert_true(PaymentOptions.options_for(battle, card.key).is_empty())


func test_the_bombs_in_the_reserve_count_toward_the_cap() -> void:
	var cap_bag := ManaBag.create_ordered([R, B, Y] as Array[int], 3, [R] as Array[int], [_bomb(), _bomb(), Y] as Array[int])

	assert_eq(cap_bag.bomb_count(), 2)
	assert_ne(cap_bag.bomb_placement_error(), "")


func test_it_cannot_be_used_when_the_enemy_bag_has_nothing_to_replace() -> void:
	var card := C.instance(1, CardCatalog.bombard)
	for contents in [[] as Array[int], [_bomb()] as Array[int]]:
		var battle: Battle = C.versus([card], [Y, R], {}, _enemy_with(contents))

		assert_false(battle.can_play(PlayRequest.new(card.key, S.ids(battle, [Y, R]))))


func test_the_reserve_bag_is_never_the_target() -> void:
	var bombard := C.instance(50, CardCatalog.bombard)
	var hand: Array[Playable] = [bombard, C.instance(51, CardCatalog.slash), C.instance(52, CardCatalog.slash), C.instance(53, CardCatalog.slash), C.instance(54, CardCatalog.slash)]
	var hero_bag: Array[int] = [Y, R, B, R, B, Y, Y, R, B]
	var hero_setup := CombatantSetup.new(S.HP, hand, hero_bag, 3, 2)
	var enemy_setup := CombatantSetup.new(S.HP, S.hand(), [R, B, Y, R] as Array[int], 3, 2, [] as Array[CombatantTrait], true)
	var battle: Battle = Battle.start(hero_setup, enemy_setup, S.ScriptedRandom.new())
	battle.end_turn([])
	battle.end_turn([])
	# 敵は3個引いて残り1個。次回の抽選に足りないので、予約袋が生成済み。
	var reserve_before: Array[int] = battle.enemy.bag.reserve_tokens()
	assert_eq(battle.enemy.bag.remaining_count(), 1)
	assert_eq(reserve_before.size(), 4)

	assert_true(C.play(battle, bombard, [Y, R]).is_ok())

	assert_eq(battle.enemy.bag.bomb_count(), 1)
	assert_true(BagToken.is_bomb(battle.enemy.bag.tokens()[0]))
	assert_eq(battle.enemy.bag.reserve_tokens(), reserve_before)


func test_the_bomb_in_the_ordered_enemy_bag_keeps_the_public_order() -> void:
	var card := C.instance(1, CardCatalog.bombard)
	var builder_enemy := {"bag_contents": [R, B, Y, R, B] as Array[int], "reveal_bag_sequence": true}
	var battle: Battle = C.versus([card], [Y, R], {}, builder_enemy)

	_play(battle, card)

	var sequence: Array[int] = battle.enemy.bag.upcoming_sequence()
	assert_eq(sequence.size(), 5)
	assert_true(BagToken.is_bomb(sequence[0]))
	assert_eq(sequence.slice(1), [B, Y, R, B] as Array[int])


func test_it_is_not_a_direct_attack_and_deals_no_damage_itself() -> void:
	var card := C.instance(1, CardCatalog.bombard)
	var battle: Battle = C.versus([card], [Y, R])

	_play(battle, card)

	assert_eq(battle.enemy.hp, S.HP)
	assert_eq(battle.hero.turn_record.plays[0].body_damage.size(), 0)
