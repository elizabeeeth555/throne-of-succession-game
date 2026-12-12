extends GutTest
## 陣営の特性の誘発（カード使用後の誘発の段。王の号令の呼び出し口）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


## 使用後の誘発で呼ばれたときの段と履歴を記録し、決めた量のバリアを得る（0なら何もしない）特性。
class RecordingTrait extends CombatantTrait:
	var _barrier: int
	var calls: Array = []
	var stages: Array[int] = []
	var stages_at_call: Array[int] = []
	var last_context: TraitContext = null

	func _init(barrier: int) -> void:
		_barrier = barrier

	func on_after_play(usage: Usage, context: TraitContext) -> void:
		calls.append([usage.user.turn_record.plays.size(), usage.user.barrier])
		stages_at_call.append_array(stages)
		last_context = context
		if _barrier > 0:
			context.gain_barrier(_barrier)


func _hero_with_traits(traits: Array[CombatantTrait]) -> Battle:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED, ManaColor.BLUE], "traits": traits})
	return builder.build()


func test_calls_the_users_trait_in_the_after_play_trigger_stage_after_the_body_with_the_play_last_in_history() -> void:
	var trait_instance := RecordingTrait.new(0)
	var battle: Battle = _hero_with_traits([trait_instance])
	var stages: Array[int] = []
	battle.stage_starting.connect(func(stage: int) -> void: stages.append(stage))
	trait_instance.stages = stages

	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))

	# 呼ばれた時点で、本体（バリア6）は解決済みで、使用後の誘発の段に入っている。
	assert_eq(trait_instance.calls, [[1, 6]])
	assert_eq(trait_instance.stages_at_call[-1], ResolutionStage.AFTER_PLAY_TRIGGERS)
	assert_eq(stages[-1], ResolutionStage.INSCRIPTIONS)


func test_a_trait_that_changed_state_is_recorded_in_the_play_and_one_that_did_not_is_not() -> void:
	var quiet := RecordingTrait.new(0)
	var active := RecordingTrait.new(2)
	var battle: Battle = _hero_with_traits([quiet, active])

	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))

	assert_eq(battle.hero.turn_record.plays.size(), 1)
	var record: PlayRecord = battle.hero.turn_record.plays[0]
	assert_eq(record.triggered.size(), 1)
	assert_same(record.triggered[0], active)
	assert_eq(battle.hero.barrier, 6 + 2)
	assert_eq(battle.hero.turn_record.barrier_gained, 6 + 2)


func test_traits_are_not_called_when_the_body_decides_the_battle() -> void:
	var trait_instance := RecordingTrait.new(2)
	var traits: Array[CombatantTrait] = [trait_instance]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.RED], "traits": traits})
	builder.enemy = Builder.CombatantState.new({"hp": 6})
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	assert_eq(battle.winner, Side.HERO)
	assert_true(trait_instance.calls.is_empty())


func test_the_opponents_traits_are_not_called_by_the_users_play() -> void:
	var trait_instance := RecordingTrait.new(2)
	var traits: Array[CombatantTrait] = [trait_instance]
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": [ManaColor.BLUE]})
	builder.enemy = Builder.CombatantState.new({"traits": traits})
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))

	assert_true(trait_instance.calls.is_empty())


func test_operations_after_the_trigger_call_ended_are_rejected() -> void:
	var trait_instance := RecordingTrait.new(0)
	var battle: Battle = _hero_with_traits([trait_instance])
	battle.play(PlayRequest.new(S.blue1_barrier6.id, S.ids(battle, [ManaColor.BLUE])))

	trait_instance.last_context.gain_barrier(1)

	assert_push_error_count(1)
	assert_eq(battle.hero.barrier, 6)


func test_battle_cannot_start_if_a_trait_is_null() -> void:
	var setup: CombatantSetup = S.setup()
	var traits: Array[CombatantTrait] = [null]
	setup.traits = traits

	assert_null(Battle.start(setup, S.setup(), S.ScriptedRandom.new()))
	assert_push_error_count(1)
