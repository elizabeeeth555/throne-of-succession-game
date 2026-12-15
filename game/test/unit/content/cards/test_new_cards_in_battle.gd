extends GutTest
## 追加した14種（M4-CARD-001 の通常10種・M4-CARD-002 のレア4種）が、戦闘画面と同じ経路
## （合法な支払いの列挙 → 支払いの選択 → 必要選択 → 戦闘の進め役）で実際に使えること。必要選択・追加の支払いも画面のとおりに付ける。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")

const SEED: int = 4242

## 敵：赤1・6ダメージの固有行動を1回使い、残りのマナの1個をプールへ保存する。
class StrikeOnceStrategy extends EnemyStrategy:
	func choose_next_play(battle: Battle) -> PlayRequest:
		if not battle.active.turn_record.plays.is_empty():
			return null
		for playable in battle.active.playables:
			var options: Array[PaymentOption] = PaymentOptions.options_for(battle, playable.key)
			if not options.is_empty():
				return PlayRequest.new(playable.key, options[0].payment)
		return null

	func choose_pool_saves(battle: Battle) -> Array[int]:
		var saved: Array[int] = []
		if not battle.active.available_mana.is_empty():
			saved.append(battle.active.available_mana[0].id)
		return saved


# 英雄：赤・青・黄を3個ずつ全部引く。手札は card と、足りない分の基本攻撃。
func _session(hand: Array) -> BattleSession:
	var cards: Array[Playable] = []
	cards.append_array(hand)
	for i in range(100, 100 + S.HAND_SIZE - hand.size()):
		cards.append(CardInstance.new(i, CardCatalog.basic_attack))
	var bag: Array[int] = [ManaColor.RED, ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE, ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW]
	var hero := CombatantSetup.new(S.HP, cards, bag, 9, S.MAX_POOL_SIZE)
	var actions: Array[Playable] = [EnemyAction.create("test_enemy.strike", CardKind.ATTACK, [CostSlot.RED] as Array[int], FixedEffect.create(Upgradable.new(6, 6)))]
	var enemy_bag: Array[int] = [ManaColor.RED, ManaColor.RED, ManaColor.RED]
	var enemy := CombatantSetup.new(1000, actions, enemy_bag, 3, 2)
	return BattleSession.create(hero, enemy, StrikeOnceStrategy.new(), SEED)


## 画面と同じ経路でカードを使う。extra は追加で支払うマナの個数（追加を認めるカードだけ）。使えたら true。
func _use(session: BattleSession, card: CardInstance, extra: int = 0) -> bool:
	var battle: Battle = session.battle
	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, card.key)
	if options.is_empty():
		return false
	var selection: PaymentSelection = PaymentSelection.create(card.key, options)
	for slot in selection.slot_count():
		if selection.selected_kind(slot) == null:
			selection.select(slot, selection.choices_for(slot)[0])
	var base: PlayRequest = selection.to_request()

	var extra_ids: Array[int] = []
	if card.effect.allows_extra_payment():
		for mana in battle.hero.available_mana:
			if extra_ids.size() < extra and not base.payment.has(mana.id):
				extra_ids.append(mana.id)
	var request := PlayRequest.new(card.key, base.payment, null, extra_ids)
	for prompt in battle.choice_prompts(request):
		prompt.apply_to(request, prompt.options[0].id)
	return session.try_play_hero(request)


func _hero_next_turn(session: BattleSession) -> void:
	var none: Array[int] = []
	assert_true(session.try_end_hero_turn(none))
	while session.battle.active_side == Side.ENEMY and not session.battle.is_over():
		session.step_enemy()


func _card(id: int, definition: CardDefinition, upgraded: bool = false) -> CardInstance:
	return CardInstance.new(id, definition, upgraded)


func test_every_new_card_is_usable_in_a_battle_with_its_own_effect() -> void:
	# [定義, 強化後か, 使った後に確かめること（戦闘の状態を受け取って真偽を返す）]
	var cases: Array = [
		["chain_blade", func(b: Battle) -> bool: return b.enemy.hp == 1000 - 4],
		["finisher", func(b: Battle) -> bool: return b.enemy.hp == 1000 - 4],
		["king_cleave", func(b: Battle) -> bool: return b.enemy.hp == 1000 - 18],
		["ignite", func(b: Battle) -> bool: return b.enemy.hp == 1000 - 1 and b.hero.has_pending_effect("ignite")],
		["intercept", func(b: Battle) -> bool: return b.hero.barrier == 5 and b.hero.has_pending_effect("intercept")],
		["barrier_release", func(b: Battle) -> bool: return b.enemy.hp == 1000 - 8],
		["barrier_extend", func(b: Battle) -> bool: return b.hero.barrier == 3 and b.hero.has_pending_effect("barrier_carry")],
		["shield_bash", func(b: Battle) -> bool: return b.enemy.hp == 1000 - 3],
		["deprive", func(b: Battle) -> bool: return b.enemy.hp == 1000 - 5 and b.hero.barrier == 4],
		["tenjin", func(b: Battle) -> bool: return b.enemy.hp == 1000 - 10],
		["warfire", func(b: Battle) -> bool: return b.hero.has_pending_effect("warfire")],
		["mirror_realm", func(b: Battle) -> bool: return b.hero.has_pending_effect("mirror_realm")],
		["guardian_oath", func(b: Battle) -> bool: return b.hero.barrier == 3 and b.hero.has_pending_effect("guardian_oath")],
	]
	for case in cases:
		var card := _card(1, CardCatalog.get_definition(case[0]))
		var session := _session([card])

		assert_true(_use(session, card), case[0])
		assert_true(session.battle.hero.is_used(card.key), case[0])
		assert_true(case[1].call(session.battle), case[0])
		assert_true(session.log.any(func(e: BattleLogEntry) -> bool: return e is PlayedEntry and e.used == card), case[0])


func test_zanshin_is_usable_after_the_intercept() -> void:
	var intercept := _card(1, CardCatalog.intercept)
	var zanshin := _card(2, CardCatalog.zanshin)
	var session := _session([intercept, zanshin])

	assert_false(_use(session, zanshin))
	assert_true(_use(session, intercept))
	assert_true(_use(session, zanshin))
	assert_true(session.battle.hero.has_pending_effect("zanshin"))


func test_tenjin_is_usable_with_extra_payment_and_the_damage_follows_the_number_of_extras() -> void:
	for case in [[1, 18], [2, 25], [3, 31], [4, 37]]:
		var tenjin := _card(1, CardCatalog.tenjin)
		var session := _session([tenjin])

		assert_true(_use(session, tenjin, case[0]))

		assert_eq(1000 - session.battle.enemy.hp, case[1])


func test_deprive_destroys_the_chosen_enemy_pool_mana_in_a_later_turn() -> void:
	var deprive := _card(1, CardCatalog.deprive)
	var session := _session([deprive])
	_hero_next_turn(session)
	assert_eq(session.battle.enemy.pool.size(), 1)

	assert_true(_use(session, deprive))

	assert_eq(session.battle.enemy.pool.size(), 0)
	assert_eq(session.battle.hero.barrier, 0)


func test_ignite_returns_a_red_paid_for_the_next_card_and_the_return_is_used_through_the_session() -> void:
	var ignite := _card(1, CardCatalog.ignite)
	var slash := _card(2, CardCatalog.slash)
	var session := _session([ignite, slash])
	assert_true(_use(session, ignite))
	var reds_before: int = session.battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.color == ManaColor.RED).size()

	assert_true(_use(session, slash))

	var reds_after: int = session.battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.color == ManaColor.RED).size()
	assert_eq(reds_after, reds_before)


func test_the_cards_work_across_the_enemy_turn_in_a_session() -> void:
	var mirror := _card(1, CardCatalog.mirror_realm)
	var session := _session([mirror, _card(2, CardCatalog.slash)])
	assert_true(_use(session, mirror))

	_hero_next_turn(session)

	# 敵の6ダメージの攻撃は無効になり、保存された量が次の攻撃カードに加算される。
	assert_eq(session.battle.hero.hp, S.HP)
	assert_eq((session.battle.hero.pending_effects[0] as MirrorSavedPending).saved, 6)
	var slash: Playable = session.battle.hero.playables[1]
	assert_true(_use(session, slash as CardInstance))
	assert_eq(1000 - session.battle.enemy.hp, 5 + 6)


func test_guardian_oath_upgraded_can_win_the_battle_at_the_end_of_the_turn_through_the_session() -> void:
	var oath := _card(1, CardCatalog.guardian_oath, true)
	var session := _session([oath])
	session.battle.enemy.hp = 2
	assert_true(_use(session, oath))
	session.battle.hero.barrier = 20

	var none: Array[int] = []
	assert_true(session.try_end_hero_turn(none))

	assert_eq(session.battle.winner, Side.HERO)
	assert_true(session.log.any(func(e: BattleLogEntry) -> bool: return e is BattleEndedEntry))
	assert_false(session.log.any(func(e: BattleLogEntry) -> bool: return e is TurnStartedEntry and e.turn == 2))
