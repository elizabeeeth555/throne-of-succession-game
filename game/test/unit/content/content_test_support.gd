extends RefCounted
## content のテストの補助：英雄（流派の初期構成）と、途中の状態の王・衛兵の戦闘。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")

const MAX_STEPS: int = 2000


## 流派の初期構成でランを始め、初戦（衛兵固定）の戦闘に入った時点の英雄の戦闘の条件。
static func hero_setup(style: int) -> CombatantSetup:
	var run := RunState.start(Hero.create(style, "テストの英雄", "test_portrait"), HeroLoadout.kit(style), EnemyRoster.encounters, 1)
	var first: Array[MapNode] = run.choices
	var error: String = run.move_to(first[0].id, EnemyRoster.encounters)
	assert(error == "", error)
	return run.create_hero_setup(CardCatalog.get_definition)


## 敵の自ターンの途中。敵の条件は definition から取り、使えるマナは当ターン抽選分の available（抽選数はその個数に合わせる）。
static func enemy_turn(definition: EnemyDefinition, available: Array, hero_hp: int = S.HP, hero_barrier: int = 0) -> Battle:
	var setup: CombatantSetup = definition.setup
	var builder := Builder.new()
	builder.active_side = Side.ENEMY
	builder.hero = Builder.CombatantState.new({"hp": hero_hp, "barrier": hero_barrier})
	builder.enemy = Builder.CombatantState.new({
		"hp": setup.hp,
		"hand": setup.playables,
		"traits": setup.traits,
		"available": available,
		"draw_count": maxi(setup.draw_count, available.size()),
		"max_pool_size": setup.max_pool_size,
		"bag_composition": setup.bag_composition,
	})
	return builder.build()


## 英雄の操作を1つ進める。使える最初のカードを色枠を先に満たす支払いで使い、なければ未使用の当ターン抽選分を前から保存して自ターンを終える。
static func hero_step(battle: Battle) -> void:
	if S.try_play_first_playable(battle):
		return
	var hero: Combatant = battle.hero
	var saves: Array[int] = []
	for mana in hero.available_mana:
		if not mana.is_carried and saves.size() < hero.max_pool_size:
			saves.append(mana.id)
	battle.end_turn(saves)
