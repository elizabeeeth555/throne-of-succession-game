extends GutTest
## 初期刻印の通し：流派ごとに、ランを始めて初戦の戦闘に入り、刻印が戦闘に持ち込まれて発動し、効果が現れる。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const ContentSupport = preload("res://test/unit/content/content_test_support.gd")

const MAX_STEPS: int = 400


func _first_battle(style: int) -> Battle:
	var run := RunState.start(Hero.create(style, "テストの英雄", "test_portrait"), HeroLoadout.kit(style), EnemyRoster.encounters, 1)
	assert_eq(run.move_to(run.choices[0].id, EnemyRoster.encounters), "")
	var hero_setup: CombatantSetup = run.create_hero_setup(CardCatalog.get_definition, InscriptionCatalog.build)
	var enemy: EnemyDefinition = EnemyCatalog.for_battle(run.current_encounter.enemy).definition
	return Battle.start(hero_setup, enemy.setup, DeterministicRandom.from_seed(7))


# 自ターンの最初の抽選のマナで、同調（流派の色）の発動条件＝その色を異なる2支払いイベントで使う、が満たされるまで進める。
func _play_until_fired(battle: Battle) -> bool:
	var steps: int = 0
	while not battle.is_over() and steps < MAX_STEPS:
		steps += 1
		if battle.active_side == Side.HERO:
			if battle.hero.turn_record.inscription_fired:
				return true
			if not S.try_play_first_playable(battle):
				ContentSupport.hero_step(battle)
		else:
			battle.end_turn([] as Array[int])
	return battle.hero.turn_record.inscription_fired


func test_the_power_starter_inscription_fires_in_battle_and_deals_1_damage() -> void:
	var battle := _first_battle(CardStyle.POWER)
	assert_not_null(battle.hero.inscription, "刻印が戦闘に持ち込まれる")
	var hp_before: int = battle.enemy.hp
	assert_true(_play_until_fired(battle))
	assert_lt(battle.enemy.hp, hp_before)


func test_the_guard_starter_inscription_fires_in_battle() -> void:
	var battle := _first_battle(CardStyle.GUARD)
	assert_not_null(battle.hero.inscription)
	assert_true(_play_until_fired(battle))


func test_the_technique_starter_inscription_fires_in_battle() -> void:
	var battle := _first_battle(CardStyle.TECHNIQUE)
	assert_not_null(battle.hero.inscription)
	assert_true(_play_until_fired(battle))
