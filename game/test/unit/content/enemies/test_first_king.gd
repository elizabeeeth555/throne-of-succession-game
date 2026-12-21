extends GutTest
## 初代王：定義の値と、汎用ボスAIでの行動。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const T = preload("res://test/unit/content/content_test_support.gd")

var _king: EnemyDefinition = EnemyCatalog.first_king


func _count(colors: Array[int], color: int) -> int:
	return colors.filter(func(c: int) -> bool: return c == color).size()


func test_the_king_has_hp_85_a_bag_of_red_3_blue_3_yellow_3_draw_3_and_pool_2() -> void:
	var setup: CombatantSetup = _king.setup

	assert_eq(_king.id, "first_king")
	assert_eq(_king.name, "初代王")
	assert_eq(setup.hp, 85)
	assert_eq(_count(setup.bag_composition, ManaColor.RED), 3)
	assert_eq(_count(setup.bag_composition, ManaColor.BLUE), 3)
	assert_eq(_count(setup.bag_composition, ManaColor.YELLOW), 3)
	assert_eq(setup.bag_composition.size(), 9)
	assert_eq(setup.draw_count, 3)
	assert_eq(setup.max_pool_size, 2)


func test_the_deck_is_five_non_upgraded_cards_slash_heavy_blow_ward_basic_defense_and_amplify() -> void:
	var ids: Array = []
	var instance_ids: Array = []
	for playable in _king.setup.playables:
		var card := playable as CardInstance
		ids.append(card.definition.id)
		instance_ids.append(card.id)
		assert_false(card.is_upgraded)

	assert_eq(ids, ["slash", "heavy_blow", "ward", "basic_defense", "amplify"])
	assert_eq(instance_ids, [1, 2, 3, 4, 5])


func test_the_trait_is_the_royal_command_with_barrier_2_and_the_strategy_is_the_generic_boss_ai() -> void:
	assert_eq(_king.setup.traits.size(), 1)
	assert_true(_king.setup.traits[0] is RoyalCommandTrait)
	assert_eq((_king.setup.traits[0] as RoyalCommandTrait).barrier, 2)
	assert_true(_king.strategy is BossStrategy)


## 王の選び方に従って自ターンを終える直前まで進め、使ったカードの種類IDを順に返す。
func _run_king_turn(battle: Battle) -> Array:
	var played: Array = []
	while not battle.is_over():
		var request: PlayRequest = _king.strategy.choose_next_play(battle)
		if request == null:
			break
		battle.play(request)
		played.append((battle.enemy.find_playable(request.playable) as CardInstance).definition.id)
	return played


func test_with_blue_and_red_it_uses_the_defense_card_first_and_also_gains_the_command_barrier() -> void:
	var battle: Battle = T.enemy_turn(_king, [ManaColor.BLUE, ManaColor.RED, ManaColor.BLUE])

	var played: Array = _run_king_turn(battle)

	# 号令専用の手順は持たないが、仮の実行で号令のバリアが状態に表れるので、防御カードを斬撃より先に使う順が選ばれる。
	assert_gt(played.find("slash"), mini(played.find("ward"), played.find("basic_defense")))
	assert_eq(battle.hero.hp, 40 - 5)
	assert_eq(battle.enemy.barrier, 4 + 3 + 2)


func test_with_yellow_2_and_red_2_it_uses_amplify_first_to_raise_the_heavy_blow_damage() -> void:
	var battle: Battle = T.enemy_turn(_king, [ManaColor.RED, ManaColor.YELLOW, ManaColor.RED, ManaColor.YELLOW])

	var played: Array = _run_king_turn(battle)

	assert_eq(played, ["amplify", "heavy_blow"])
	# 11×1.5＝16.5→16。
	assert_eq(battle.hero.hp, 40 - 16)


func test_when_it_can_defeat_the_hero_it_chooses_the_plan_that_does() -> void:
	var battle: Battle = T.enemy_turn(_king, [ManaColor.RED, ManaColor.BLUE, ManaColor.RED], 11)

	_run_king_turn(battle)

	assert_eq(battle.winner, Side.ENEMY)


## 英雄（流派の初期構成）と王の戦闘を、種を固定して決着まで進める。英雄は hero_strategy があればその選び方で、なければ単純な手順（使える最初のカード）で動く。
## 王の選択は毎回合法で、保存は保存資格とプール上限を守る。{battle, king_plays} を返す。
func _run_battle(hero: CombatantSetup, seed_value: int, hero_strategy: EnemyStrategy = null) -> Dictionary:
	var battle := Battle.start(hero, _king.setup, DeterministicRandom.from_seed(seed_value))
	var king_plays: Array[PlayRecord] = []
	var step: int = 0
	while step < T.MAX_STEPS and not battle.is_over():
		step += 1
		if battle.active_side == Side.HERO:
			if hero_strategy == null:
				T.hero_step(battle)
			else:
				var hero_request: PlayRequest = hero_strategy.choose_next_play(battle)
				if hero_request != null:
					battle.play(hero_request)
				else:
					battle.end_turn(hero_strategy.choose_pool_saves(battle))
			continue

		var request: PlayRequest = _king.strategy.choose_next_play(battle)
		if request != null:
			assert_true(battle.play(request).is_ok())
			king_plays.append(battle.enemy.turn_record.plays[battle.enemy.turn_record.plays.size() - 1])
			continue

		var saves: Array[int] = _king.strategy.choose_pool_saves(battle)
		assert_true(saves.size() <= _king.setup.max_pool_size)
		for id in saves:
			for mana in battle.enemy.available_mana:
				if mana.id == id:
					assert_false(mana.is_carried)
		assert_eq(battle.end_turn(saves), "")
	return {"battle": battle, "king_plays": king_plays}


func test_a_battle_with_the_hero_goes_to_a_decision_and_the_king_acts_including_the_command_and_amplify() -> void:
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		var king_plays: Array[PlayRecord] = []
		for seed_value in range(1, 21):
			var result: Dictionary = _run_battle(T.hero_setup(style), seed_value)
			var battle: Battle = result["battle"]

			assert_true(battle.is_over(), "style %d seed %d で決着しなかった" % [style, seed_value])
			var loser: Combatant = battle.get_combatant(Side.ENEMY if battle.winner == Side.HERO else Side.HERO)
			assert_eq(loser.hp, 0)
			king_plays.append_array(result["king_plays"])

		assert_true(king_plays.any(func(p: PlayRecord) -> bool: return p.triggered.size() > 0), "style %d" % style)
		var used: Dictionary = {}
		for play in king_plays:
			used[(play.used as CardInstance).definition.id] = true
		for id in ["slash", "heavy_blow", "ward", "basic_defense", "amplify"]:
			assert_true(used.has(id), "style %d: %s が使われなかった" % [style, id])


func test_a_battle_where_the_hero_is_also_driven_by_the_generic_boss_ai_goes_to_a_decision() -> void:
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		for seed_value in range(1, 11):
			var result: Dictionary = _run_battle(T.hero_setup(style), seed_value, BossStrategy.new())

			assert_true((result["battle"] as Battle).is_over(), "style %d seed %d で決着しなかった" % [style, seed_value])


func test_a_battle_with_the_same_seed_ends_in_the_same_course() -> void:
	var first: String = _trace(7)

	assert_eq(_trace(7), first)


func _trace(seed_value: int) -> String:
	var result: Dictionary = _run_battle(T.hero_setup(CardStyle.GUARD), seed_value)
	var battle: Battle = result["battle"]
	var parts: PackedStringArray = []
	for play: PlayRecord in result["king_plays"]:
		parts.append("%s[%s]" % [play.used.key, "/".join(S.ids_of(play.paid).map(func(i: int) -> String: return str(i)))])
	return "%s:%d/%d:%s" % [str(battle.winner), battle.hero.hp, battle.enemy.hp, ",".join(parts)]
