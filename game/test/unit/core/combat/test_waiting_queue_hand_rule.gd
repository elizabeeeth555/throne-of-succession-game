extends GutTest
## 待機キュー付きの循環制の手札の規則（M4-SIM-002）：補充は手札の一番右、使用済みはターン終了時にデッキの後ろへ、使い切りは戻らない。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")


class ExhaustEffect extends CardEffect:
	func exhausts_on_use() -> bool:
		return true


func _card(id: int, effect: CardEffect = null) -> CardInstance:
	var definition := CardDefinition.create("test_wq_%d" % id, "カード%d" % id, CardKind.ATTACK, CardStyle.COMMON, [] as Array[int], effect if effect != null else S.DamageAndBarrierEffect.new(1, 0))
	return CardInstance.new(id, definition, false)


func _session(count: int = 6, effects: Dictionary = {}) -> BattleSession:
	var deck: Array[Playable] = []
	for i in count:
		deck.append(_card(i + 1, effects.get(i + 1)))
	var rule := WaitingQueueHandRule.create(deck, 3)
	var setup := CombatantSetup.new(40, rule.initial_hand(), S.STANDARD_BAG.duplicate(), 3, 2)
	var enemy := CombatantSetup.new(1000, S.hand(), S.STANDARD_BAG.duplicate(), 3, 2)
	return BattleSession.create(setup, enemy, NullStrategy.new(), 1, rule)


class NullStrategy extends EnemyStrategy:
	pass


func _keys(cards: Array) -> Array:
	return cards.map(func(c: Playable) -> Variant: return c.key)


func _play(session: BattleSession, key: int) -> void:
	assert_true(session.try_play_hero(PlayRequest.new(key, [] as Array[int])))


func test_the_first_cards_are_the_hand_and_the_rest_the_deck_in_order() -> void:
	var session := _session()
	var rule := session.hand_rule as WaitingQueueHandRule

	assert_eq(_keys(session.battle.hero.playables), [1, 2, 3])
	assert_eq(_keys(rule.deck_cards()), [4, 5, 6])
	assert_eq(rule.used_cards().size(), 0)


func test_a_used_card_leaves_the_hand_and_the_deck_top_enters_at_the_right_end() -> void:
	var session := _session()
	var rule := session.hand_rule as WaitingQueueHandRule

	_play(session, 1)

	assert_eq(_keys(session.battle.hero.playables), [2, 3, 4])
	assert_eq(_keys(rule.deck_cards()), [5, 6])
	assert_eq(_keys(rule.used_cards()), [1])


func test_used_cards_pile_up_in_use_order_and_return_to_the_deck_bottom_at_turn_end() -> void:
	var session := _session()
	var rule := session.hand_rule as WaitingQueueHandRule
	_play(session, 2)
	_play(session, 1)

	assert_eq(_keys(rule.used_cards()), [2, 1])
	assert_eq(_keys(session.battle.hero.playables), [3, 4, 5])
	assert_eq(_keys(rule.deck_cards()), [6], "使用済みは手番の間デッキに戻らない")

	assert_true(session.try_end_hero_turn([] as Array[int]))

	assert_eq(_keys(rule.deck_cards()), [6, 2, 1])
	assert_eq(rule.used_cards().size(), 0)
	assert_eq(_keys(session.battle.hero.playables), [3, 4, 5])


func test_the_hand_shrinks_when_the_deck_runs_out() -> void:
	var session := _session(5)
	var rule := session.hand_rule as WaitingQueueHandRule
	_play(session, 1)
	_play(session, 2)
	assert_eq(_keys(session.battle.hero.playables), [3, 4, 5])
	assert_eq(rule.deck_cards().size(), 0)

	_play(session, 3)

	assert_eq(_keys(session.battle.hero.playables), [4, 5])


func test_an_exhausting_card_goes_to_neither_the_used_pile_nor_the_deck() -> void:
	var session := _session(6, {1: ExhaustEffect.new()})
	var rule := session.hand_rule as WaitingQueueHandRule
	_play(session, 1)
	session.try_end_hero_turn([] as Array[int])

	assert_eq(_keys(rule.exhausted_cards()), [1])
	assert_eq(_keys(rule.deck_cards()), [5, 6])
	assert_eq(_keys(session.battle.hero.playables), [2, 3, 4])


func test_an_effect_resolves_before_the_replacement_enters() -> void:
	var seen: Array = []
	var session := _session(6, {1: S.ActionEffect.new(func(_context: EffectContext) -> void: pass)})
	var battle := session.battle
	battle.stage_starting.connect(func(stage: int) -> void:
		if stage == ResolutionStage.CARD_BODY:
			seen.append(_keys(battle.hero.playables)))

	_play(session, 1)

	assert_eq(seen, [[1, 2, 3]], "本体の解決の時点では、まだ補充されていない")
	assert_eq(_keys(battle.hero.playables), [2, 3, 4])


func test_create_rejects_a_hand_not_smaller_than_the_deck_and_duplicate_keys() -> void:
	var deck: Array[Playable] = [_card(1), _card(2), _card(3)]
	assert_null(WaitingQueueHandRule.create(deck, 3))
	var duplicated: Array[Playable] = [_card(1), _card(1), _card(2), _card(3)]
	assert_null(WaitingQueueHandRule.create(duplicated, 3))
	assert_push_error_count(2)
