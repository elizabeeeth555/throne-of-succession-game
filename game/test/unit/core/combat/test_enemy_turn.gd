extends GutTest
## 敵ターンの進め役（英雄と敵が交互に行動。固有行動はマナが許す限り反復可能）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")

static var red_damage6: EnemyAction = EnemyAction.create("test_enemy.red_damage6", CardKind.ATTACK, [CostSlot.RED], S.DamageAndBarrierEffect.new(6, 0))
## コストのない固有行動。マナが尽きないので、選び方が止まらなければ同じ自ターンに際限なく使える。
static var free_barrier1: EnemyAction = EnemyAction.create("test_enemy.free_barrier1", CardKind.DEFENSE, [], S.DamageAndBarrierEffect.new(0, 1))


## 決めた順に使うものを返し、使い切ったら使わない（自ターンを終える）選び方。
class ScriptedStrategy extends EnemyStrategy:
	var saves: Array[int] = []
	var _plays: Array[PlayRequest]
	var _next: int = 0

	func _init(plays: Array[PlayRequest] = []) -> void:
		_plays = plays

	func choose_next_play(_battle: Battle) -> PlayRequest:
		if _next < _plays.size():
			_next += 1
			return _plays[_next - 1]
		return null

	func choose_pool_saves(_battle: Battle) -> Array[int]:
		return saves


func _create_enemy_turn(available: Array) -> Battle:
	var enemy_hand: Array[Playable] = [red_damage6, free_barrier1]
	var builder := Builder.new()
	builder.enemy = Builder.CombatantState.new({"hand": enemy_hand, "draw_count": 2, "max_pool_size": 1, "available": available})
	builder.active_side = Side.ENEMY
	return builder.build()


func _requests(request: PlayRequest, count: int) -> Array[PlayRequest]:
	var result: Array[PlayRequest] = []
	for i in count:
		result.append(request)
	return result


func test_if_the_strategy_returns_something_to_use_it_is_used_once() -> void:
	var battle: Battle = _create_enemy_turn([ManaColor.RED, ManaColor.BLUE])
	var red: Array[int] = S.ids(battle, [ManaColor.RED])
	var plays: Array[PlayRequest] = [PlayRequest.new(red_damage6.id, red)]

	var result: EnemyStepResult = EnemyTurn.step(battle, ScriptedStrategy.new(plays))

	assert_eq(result.kind, EnemyStepResult.PLAYED)
	assert_same(result.record.used, red_damage6)
	assert_eq(S.ids_of(result.record.paid), red)
	assert_eq(battle.hero.hp, S.HP - 6)
	assert_eq(battle.active_side, Side.ENEMY)


func test_if_the_strategy_does_not_use_anything_the_turn_ends_with_the_chosen_saves() -> void:
	var battle: Battle = _create_enemy_turn([ManaColor.RED, ManaColor.BLUE])
	var blue: Array[int] = S.ids(battle, [ManaColor.BLUE])
	var strategy := ScriptedStrategy.new()
	strategy.saves = blue

	var result: EnemyStepResult = EnemyTurn.step(battle, strategy)

	assert_eq(result.kind, EnemyStepResult.TURN_ENDED)
	assert_eq(battle.active_side, Side.HERO)
	assert_eq(S.ids_of(battle.enemy.pool), blue)


func test_when_the_use_decides_the_battle_the_play_record_is_returned_with_the_battle_decided() -> void:
	var enemy_hand: Array[Playable] = [red_damage6]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hp": 6})
	builder.enemy = Builder.CombatantState.new({"hand": enemy_hand, "draw_count": 1, "max_pool_size": 0, "available": [ManaColor.RED]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()
	var plays: Array[PlayRequest] = [PlayRequest.new(red_damage6.id, S.ids(battle, [ManaColor.RED]))]

	var result: EnemyStepResult = EnemyTurn.step(battle, ScriptedStrategy.new(plays))

	assert_eq(result.kind, EnemyStepResult.PLAYED)
	assert_eq(battle.winner, Side.ENEMY)


func test_once_plays_in_a_turn_reach_the_limit_it_fails_without_using_more_and_state_is_unchanged() -> void:
	var battle: Battle = _create_enemy_turn([ManaColor.RED])
	var strategy := ScriptedStrategy.new(_requests(PlayRequest.new(free_barrier1.id, []), EnemyTurn.MAX_PLAYS_PER_TURN + 1))
	for i in EnemyTurn.MAX_PLAYS_PER_TURN:
		assert_eq(EnemyTurn.step(battle, strategy).kind, EnemyStepResult.PLAYED)
	var before: String = S.snapshot(battle)

	var result: EnemyStepResult = EnemyTurn.step(battle, strategy)

	assert_eq(result.kind, EnemyStepResult.FAILED)
	assert_ne(result.error, "")
	assert_eq(S.snapshot(battle), before)
	assert_eq(battle.enemy.turn_record.plays.size(), EnemyTurn.MAX_PLAYS_PER_TURN)


func test_the_turn_can_be_ended_even_after_using_up_to_the_limit() -> void:
	var battle: Battle = _create_enemy_turn([ManaColor.RED])
	var strategy := ScriptedStrategy.new(_requests(PlayRequest.new(free_barrier1.id, []), EnemyTurn.MAX_PLAYS_PER_TURN))
	for i in EnemyTurn.MAX_PLAYS_PER_TURN:
		EnemyTurn.step(battle, strategy)

	assert_eq(EnemyTurn.step(battle, strategy).kind, EnemyStepResult.TURN_ENDED)
	assert_eq(battle.active_side, Side.HERO)


func test_the_limit_is_32() -> void:
	# 衛兵は1自ターンに1回、今後の敵もマナの個数で1桁に収まる。上限は止まらない選び方の止め役なので余裕を持たせる。
	assert_eq(EnemyTurn.MAX_PLAYS_PER_TURN, 32)


func test_it_cannot_step_on_the_heros_turn() -> void:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED]})
	var battle: Battle = builder.build()

	assert_eq(EnemyTurn.step(battle, ScriptedStrategy.new()).kind, EnemyStepResult.FAILED)


func test_it_cannot_step_after_the_decision() -> void:
	var enemy_hand: Array[Playable] = [red_damage6]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hp": 6})
	builder.enemy = Builder.CombatantState.new({"hand": enemy_hand, "draw_count": 1, "max_pool_size": 0, "available": [ManaColor.RED]})
	builder.active_side = Side.ENEMY
	var battle: Battle = builder.build()
	battle.play(PlayRequest.new(red_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(EnemyTurn.step(battle, ScriptedStrategy.new()).kind, EnemyStepResult.FAILED)
