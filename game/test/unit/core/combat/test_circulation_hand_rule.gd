extends GutTest
## 循環制の手札の規則：列の先頭が手札、使ったカードは列の後ろへ、即時に次のカードが手札へ入る。

func _deck(size: int = 10) -> Array[Playable]:
	var deck: Array[Playable] = []
	for i in size:
		deck.append(CardInstance.new(i + 1, CardCatalog.basic_attack, false))
	return deck


func _keys(playables: Array) -> Array:
	return playables.map(func(p: Playable) -> Variant: return p.key)


func test_the_hand_is_the_head_of_the_queue_and_upcoming_is_the_next_cards() -> void:
	var rule := CirculationHandRule.create(_deck(), 3)

	assert_eq(_keys(rule.initial_hand()), [1, 2, 3])
	assert_eq(_keys(rule.upcoming(3)), [4, 5, 6])


func test_invalid_hand_sizes_and_duplicate_keys_are_rejected() -> void:
	assert_null(CirculationHandRule.create(_deck(), 4))
	assert_null(CirculationHandRule.create(_deck(5), 5))
	var dup: Array[Playable] = [CardInstance.new(1, CardCatalog.basic_attack, false), CardInstance.new(1, CardCatalog.basic_defense, false)]
	assert_null(CirculationHandRule.create(dup, 3))
	assert_push_error_count(3)


func test_a_played_card_goes_to_the_back_and_the_next_card_enters_the_hand_at_once() -> void:
	var built := BattleSimulation.create_circulation_hero(3)
	var enemy := BattleSimulation.enemy()
	var session := BattleSession.create(built["hero"], enemy.setup, enemy.strategy, 7, built["rule"])
	var rule: CirculationHandRule = built["rule"]
	var hero := session.battle.hero
	var before := _keys(hero.playables)

	rule.on_hero_played(session.battle, before[1])

	assert_eq(_keys(hero.playables), [before[0], before[2], 4])
	assert_eq(_keys(rule.upcoming(3)), [5, 6, 7])
	rule.on_hero_played(session.battle, 4)
	assert_eq(_keys(hero.playables), [before[0], before[2], 5])


func test_the_card_returns_after_a_full_cycle_with_five_cards_in_hand() -> void:
	var rule := CirculationHandRule.create(_deck(), 5)
	assert_eq(_keys(rule.upcoming(5)), [6, 7, 8, 9, 10])

	var built := BattleSimulation.create_circulation_hero(5)
	var enemy := BattleSimulation.enemy()
	var session := BattleSession.create(built["hero"], enemy.setup, enemy.strategy, 7, built["rule"])
	var r: CirculationHandRule = built["rule"]
	for i in 5:
		r.on_hero_played(session.battle, session.battle.hero.playables[0].key)

	assert_eq(_keys(session.battle.hero.playables), [6, 7, 8, 9, 10])
	assert_eq(_keys(r.upcoming(5)), [1, 2, 3, 4, 5])
