extends GutTest
## 敵の定義。

var _strike: EnemyAction


func before_each() -> void:
	_strike = EnemyAction.create("test_enemy.strike", CardKind.ATTACK, [CostSlot.RED] as Array[int], FixedEffect.create(Upgradable.new(6, 6)))


func _setup(playables: Array[Playable]) -> CombatantSetup:
	return CombatantSetup.new(10, playables, [ManaColor.RED] as Array[int], 1, 0)


func test_it_has_the_enemy_id_and_name() -> void:
	var definition := EnemyDefinition.create("test_enemy", "テストの敵", _setup([_strike] as Array[Playable]), SootBladeSentryStrategy.new())

	assert_eq(definition.id, "test_enemy")
	assert_eq(definition.name, "テストの敵")


func test_the_first_half_of_a_unique_action_id_must_be_the_enemy_id() -> void:
	assert_null(EnemyDefinition.create("other_enemy", "テストの敵", _setup([_strike] as Array[Playable]), SootBladeSentryStrategy.new()))
	assert_push_error_count(1)


func test_an_enemy_id_is_required() -> void:
	assert_null(EnemyDefinition.create("", "テストの敵", _setup([_strike] as Array[Playable]), SootBladeSentryStrategy.new()))
	assert_push_error_count(1)


func test_a_name_setup_and_strategy_are_required() -> void:
	var setup := _setup([_strike] as Array[Playable])
	assert_null(EnemyDefinition.create("test_enemy", " ", setup, SootBladeSentryStrategy.new()))
	assert_null(EnemyDefinition.create("test_enemy", "テストの敵", null, SootBladeSentryStrategy.new()))
	assert_null(EnemyDefinition.create("test_enemy", "テストの敵", setup, null))
	assert_push_error_count(3)


func test_the_sentry_id_is_the_same_as_the_first_half_of_its_unique_action_ids() -> void:
	var sentry: EnemyDefinition = EnemyCatalog.soot_blade_sentry

	assert_eq(sentry.id, "soot_blade_sentry")
	for playable in sentry.setup.playables:
		assert_true(playable is EnemyAction)
		assert_true(EnemyActionId.belongs_to((playable as EnemyAction).id, sentry.id))
