extends GutTest
## 英雄と煤刃の衛兵の1戦闘を、乱数の種を固定して決着まで通しで動かす確認。英雄は3流派それぞれの初期デッキで戦う。

const T = preload("res://test/unit/content/content_test_support.gd")

const MAX_STEPS: int = 500

var _sentry: EnemyDefinition = EnemyCatalog.soot_blade_sentry

## 英雄の流派と、その初期手札に加わる流派のカード（力は強撃、護は受け流し、技は分岐術）。
var _styles: Array = [
	[CardStyle.POWER, "power_strike"],
	[CardStyle.GUARD, "parry"],
	[CardStyle.TECHNIQUE, "branch_art"],
]


func test_a_battle_with_a_fixed_seed_ends_in_a_decision_and_the_sentry_uses_a_legal_action_every_turn() -> void:
	for case in _styles:
		var winners: Dictionary = {}
		var hero_played: Dictionary = {}
		for seed_value in range(1, 21):
			var battle := Battle.start(T.hero_setup(case[0]), _sentry.setup, DeterministicRandom.from_seed(seed_value))
			var sentry_turns: int = 0

			var step: int = 0
			while step < MAX_STEPS and not battle.is_over():
				step += 1
				if battle.active_side == Side.HERO:
					T.hero_step(battle)
					for play in battle.hero.turn_record.plays:
						hero_played[(play.used as CardInstance).definition.id] = true
					continue

				var request: PlayRequest = _sentry.strategy.choose_next_play(battle)
				if request != null:
					battle.play(request)
					continue

				# 合法な行動があれば必ず使う。衛兵は抽選1でどの色にも合う行動があるので、毎ターン1回使ってマナが残らない。
				assert_eq(battle.enemy.available_mana.size(), 0)
				assert_eq(battle.enemy.turn_record.plays.size(), 1)
				sentry_turns += 1
				battle.end_turn(_sentry.strategy.choose_pool_saves(battle))

				# 衛兵の自ターンが終わったら、抽選1・プール0の値どおりに英雄の自ターンへ移っている。
				assert_eq(battle.enemy.pool.size(), 0)
				assert_eq(battle.active_side, Side.HERO)

			assert_true(battle.is_over(), "seed %d で決着しなかった" % seed_value)
			assert_true(sentry_turns > 0, "seed %d で衛兵の自ターンが来なかった" % seed_value)
			var loser: Combatant = battle.get_combatant(Side.ENEMY if battle.winner == Side.HERO else Side.HERO)
			assert_eq(loser.hp, 0)
			winners[battle.winner] = true

		# 英雄の手札と衛兵の値の差から、この単純な手順でも英雄が勝つ種がある。
		assert_true(winners.has(Side.HERO), "style %d" % case[0])
		# 基本補助と流派のカードも実際に使われている（使えないまま決着した確認にならないように）。
		assert_true(hero_played.has("basic_support"), "style %d" % case[0])
		assert_true(hero_played.has(case[1]), "style %d" % case[0])


func test_a_battle_with_the_same_seed_ends_in_the_same_course() -> void:
	for case in _styles:
		var first: String = _run(case[0], 7)

		# 決着していれば、結果の先頭に勝者が入る。
		assert_true(first.begins_with("%d:" % Side.HERO) or first.begins_with("%d:" % Side.ENEMY), first)
		assert_eq(_run(case[0], 7), first)


## 種を固定して決着まで進め、経過（各操作の後の両陣営のHP・バリア）と結果を文字列にする。
func _run(style: int, seed_value: int) -> String:
	var battle := Battle.start(T.hero_setup(style), _sentry.setup, DeterministicRandom.from_seed(seed_value))
	var log: PackedStringArray = []
	var step: int = 0
	while step < MAX_STEPS and not battle.is_over():
		step += 1
		if battle.active_side == Side.HERO:
			T.hero_step(battle)
		else:
			var request: PlayRequest = _sentry.strategy.choose_next_play(battle)
			if request != null:
				battle.play(request)
			else:
				battle.end_turn(_sentry.strategy.choose_pool_saves(battle))
		log.append("%d/%d-%d/%d" % [battle.hero.hp, battle.hero.barrier, battle.enemy.hp, battle.enemy.barrier])
	return "%s:%s" % [str(battle.winner), ",".join(log)]
