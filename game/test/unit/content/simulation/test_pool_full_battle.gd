extends GutTest
## 3流派プール検証（M4-SIM-002）：3流派で戦闘を開始し、最後まで戦える（決着まで通せる）。

const R := ManaColor.RED


## 手札の使えるカードを先頭から1枚使う（必要な選択は先頭の選択肢）。使えたら true。
func _play_one(session: BattleSession) -> bool:
	var battle := session.battle
	for card in battle.hero.playables:
		for option in PaymentOptions.options_for(battle, card.key):
			var request := PlayRequest.new(card.key, option.payment, null, [] as Array[int], {}, option.paid_colors)
			for prompt in battle.choice_prompts(request):
				if prompt is CardChoicePrompt:
					# カードを選ぶ選択（整列・底送り・サーチ）は、選択肢の先頭から選ぶ枚数ぶん。
					var picked: Array = []
					for card_option in (prompt as CardChoicePrompt).cards.slice(0, (prompt as CardChoicePrompt).pick_count):
						picked.append(card_option.key)
					prompt.apply_to(request, picked)
					continue
				var pick: Variant = prompt.options[0].id
				if prompt.chooses_color:
					pick = {"mana": prompt.options[0].id, "color": ChoicePrompt.colors_for(prompt.options[0])[0]}
					if not prompt.draw_colors.is_empty():
						pick["draw"] = prompt.draw_colors[0]
				prompt.apply_to(request, pick)
			if session.try_play_hero(request):
				return true
	return false


func _fight(style: int, seed_value: int) -> BattleSession:
	var built := BattleSimulation.create_pool_hero(style, seed_value)
	var enemy := BattleSimulation.enemy()
	var session := BattleSession.create(built["hero"], enemy.setup, enemy.strategy, seed_value, built["rule"])
	var steps: int = 0
	while not session.battle.is_over() and steps < 1500:
		steps += 1
		if session.battle.active_side == Side.HERO:
			if not _play_one(session):
				session.try_end_hero_turn([] as Array[int])
		else:
			var result := session.step_enemy()
			assert_ne(result.kind, EnemyStepResult.FAILED, result.error)
			if result.kind == EnemyStepResult.FAILED:
				break
	return session


func test_every_style_plays_battles_through_to_a_decision() -> void:
	var hero_wins: int = 0
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		for seed_value in range(1, 13):
			var session := _fight(style, seed_value)
			assert_true(session.battle.is_over(), "style %d seed %d" % [style, seed_value])
			if session.battle.winner == Side.HERO:
				hero_wins += 1
	assert_gt(hero_wins, 0, "英雄が勝てる戦闘がある")


func test_the_deck_cycles_and_every_card_stays_accounted_for() -> void:
	var built := BattleSimulation.create_pool_hero(CardStyle.POWER, 3)
	var enemy := BattleSimulation.enemy()
	var session := BattleSession.create(built["hero"], enemy.setup, enemy.strategy, 3, built["rule"])
	var rule := built["rule"] as WaitingQueueHandRule
	for turn in 3:
		_play_one(session)
		var total: int = session.battle.hero.playables.size() + rule.deck_cards().size() + rule.used_cards().size() + rule.exhausted_cards().size()
		assert_eq(total, 10)
		session.try_end_hero_turn([] as Array[int])
		while session.battle.active_side == Side.ENEMY and not session.battle.is_over():
			session.step_enemy()
		if session.battle.is_over():
			break
	assert_eq(rule.used_cards().size(), 0, "使用済みは自ターン終了時にデッキへ戻っている")
