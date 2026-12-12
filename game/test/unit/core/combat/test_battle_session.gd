extends GutTest
## 戦闘1回の進め役（交互ターン、不正な多重入力で二重解決させない、戦闘ログ閲覧入口）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const P = preload("res://test/unit/core/combat/pending_effect_test_support.gd")

const SEED: int = 12345

static var enemy_red_damage6: EnemyAction = EnemyAction.create("test_enemy.red_damage6", CardKind.ATTACK, [CostSlot.RED], S.DamageAndBarrierEffect.new(6, 0))


## 使えるものの並び順で先のものを、合法な支払いの列挙の先頭で使う選び方。
class FirstLegalStrategy extends EnemyStrategy:
	func choose_next_play(battle: Battle) -> PlayRequest:
		for playable in battle.active.playables:
			var options: Array[PaymentOption] = PaymentOptions.options_for(battle, playable.key)
			if not options.is_empty():
				return PlayRequest.new(playable.key, options[0].payment)
		return null

	func choose_pool_saves(_battle: Battle) -> Array[int]:
		return []


## いつも同じものを使い続ける（止まらない）選び方。
class AlwaysStrategy extends EnemyStrategy:
	var _request: PlayRequest

	func _init(request: PlayRequest) -> void:
		_request = request

	func choose_next_play(_battle: Battle) -> PlayRequest:
		return _request

	func choose_pool_saves(_battle: Battle) -> Array[int]:
		return []


## 使うたびにバリア1を得る特性。
class BarrierOnPlayTrait extends CombatantTrait:
	func on_after_play(_usage: Usage, context: TraitContext) -> void:
		context.gain_barrier(1)


## 英雄はテスト用の手札で、袋が赤だけなので毎ターン赤3個を引く。
func _hero(hand: Variant = null, hp: int = S.HP, traits: Array[CombatantTrait] = []) -> CombatantSetup:
	var bag: Array[int] = []
	for i in 9:
		bag.append(ManaColor.RED)
	var cards: Array[Playable] = hand if hand != null else S.hand()
	return CombatantSetup.new(hp, cards, bag, S.DRAW_COUNT, S.MAX_POOL_SIZE, traits)


## 敵は赤1で6ダメージの固有行動だけを持ち、袋が赤だけなので毎ターン赤1個を引いて1回使う。
func _enemy(hp: int = S.HP, action: EnemyAction = enemy_red_damage6) -> CombatantSetup:
	var actions: Array[Playable] = [action]
	var bag: Array[int] = [ManaColor.RED]
	return CombatantSetup.new(hp, actions, bag, 1, 0)


func _create(hero: CombatantSetup = null, enemy: CombatantSetup = null, strategy: EnemyStrategy = null) -> BattleSession:
	return BattleSession.create(hero if hero != null else _hero(), enemy if enemy != null else _enemy(), strategy if strategy != null else FirstLegalStrategy.new(), SEED)


func _red_card(session: BattleSession) -> PlayRequest:
	for mana in session.battle.hero.available_mana:
		if mana.color == ManaColor.RED:
			return PlayRequest.new(S.red1_damage6.id, [mana.id])
	return null


func _entries_of(session: BattleSession, script: Script, from: int = 0) -> Array:
	return session.log.slice(from).filter(func(e: BattleLogEntry) -> bool: return is_instance_of(e, script))


func _assert_vitals(entry: BattleLogEntry, side: int, hp_before: int, hp_after: int, barrier_before: int, barrier_after: int) -> void:
	assert_true(entry is VitalsChangedEntry)
	assert_eq([entry.side, entry.hp_before, entry.hp_after, entry.barrier_before, entry.barrier_after], [side, hp_before, hp_after, barrier_before, barrier_after])


func _has_vitals(entries: Array, side: int, hp_before: int, hp_after: int, barrier_before: int, barrier_after: int) -> bool:
	for entry in entries:
		if entry is VitalsChangedEntry and [entry.side, entry.hp_before, entry.hp_after, entry.barrier_before, entry.barrier_after] == [side, hp_before, hp_after, barrier_before, barrier_after]:
			return true
	return false


func test_it_starts_a_battle_from_the_seed_and_records_the_start_of_the_heros_first_turn() -> void:
	var session: BattleSession = _create()

	assert_eq(session.seed_value, SEED)
	assert_eq(session.turn, 1)
	assert_eq(session.battle.active_side, Side.HERO)
	assert_eq(session.log.size(), 1)
	var started: TurnStartedEntry = session.log[0]
	assert_true(started is TurnStartedEntry)
	assert_eq(started.side, Side.HERO)
	assert_eq(started.turn, 1)
	assert_true(started.carried.is_empty())
	assert_eq(S.ids_of(started.drawn), S.ids_of(session.battle.hero.available_mana))


func test_the_same_seed_draws_the_same_mana() -> void:
	var mixed := CombatantSetup.new(S.HP, S.hand(), S.STANDARD_BAG, S.DRAW_COUNT, S.MAX_POOL_SIZE)

	var first: BattleSession = BattleSession.create(mixed, _enemy(), FirstLegalStrategy.new(), SEED)
	var second: BattleSession = BattleSession.create(mixed, _enemy(), FirstLegalStrategy.new(), SEED)

	assert_eq(S.colors_of(first.battle.hero.available_mana), S.colors_of(second.battle.hero.available_mana))


func test_when_a_trait_triggers_after_a_use_the_trigger_is_recorded_after_the_use() -> void:
	var trait_instance := BarrierOnPlayTrait.new()
	var traits: Array[CombatantTrait] = [trait_instance]
	var session: BattleSession = _create(_hero(null, S.HP, traits))

	assert_true(session.try_play_hero(_red_card(session)))

	var entries: Array = session.log.slice(1)
	assert_true(entries[0] is PlayedEntry)
	assert_true(entries[1] is TraitTriggeredEntry)
	assert_eq(entries[1].side, Side.HERO)
	assert_same(entries[1].trait_instance, trait_instance)
	assert_true(_has_vitals(entries, Side.HERO, S.HP, S.HP, 0, 1))


func test_when_the_hero_uses_a_card_the_use_the_payment_and_the_hp_change_are_recorded() -> void:
	var session: BattleSession = _create()
	var request: PlayRequest = _red_card(session)
	var paid_id: int = request.payment[0]

	assert_true(session.try_play_hero(request))

	assert_eq(session.battle.enemy.hp, S.HP - 6)
	var entries: Array = session.log.slice(1)
	var played: PlayedEntry = entries[0]
	assert_true(played is PlayedEntry)
	assert_eq(played.side, Side.HERO)
	assert_same(played.used, S.red1_damage6)
	assert_eq(S.ids_of(played.paid), [paid_id])
	_assert_vitals(entries[1], Side.ENEMY, S.HP, S.HP - 6, 0, 0)
	assert_eq(entries.size(), 2)


func test_passing_the_same_use_twice_does_nothing_and_returns_false_the_second_time() -> void:
	var session: BattleSession = _create()
	var request: PlayRequest = _red_card(session)
	assert_true(session.try_play_hero(request))
	var before: String = S.snapshot(session.battle)
	var log_count: int = session.log.size()

	assert_false(session.try_play_hero(request))

	assert_eq(S.snapshot(session.battle), before)
	assert_eq(session.log.size(), log_count)


func test_an_illegal_use_does_nothing_and_returns_false() -> void:
	var session: BattleSession = _create()
	var before: String = S.snapshot(session.battle)

	# 青のカードを赤で払う。
	assert_false(session.try_play_hero(PlayRequest.new(S.blue1_barrier6.id, [session.battle.hero.available_mana[0].id])))

	assert_eq(S.snapshot(session.battle), before)
	assert_eq(session.log.size(), 1)


func test_passing_a_legal_use_of_the_enemy_on_the_enemys_turn_does_nothing_and_returns_false() -> void:
	var session: BattleSession = _create()
	assert_true(session.try_end_hero_turn([]))
	# 敵の手番では、敵の固有行動の要求は戦闘として合法なので、手番の確かめがなければ解決されてしまう。
	var option: PaymentOption = PaymentOptions.options_for(session.battle, enemy_red_damage6.id)[0]
	var before: String = S.snapshot(session.battle)
	var log_count: int = session.log.size()

	assert_false(session.try_play_hero(PlayRequest.new(enemy_red_damage6.id, option.payment)))

	assert_eq(S.snapshot(session.battle), before)
	assert_eq(session.log.size(), log_count)


func test_when_the_hero_ends_the_turn_the_saved_mana_and_the_start_of_the_enemys_turn_are_recorded() -> void:
	var session: BattleSession = _create()
	var saved: Array[Mana] = session.battle.hero.available_mana.slice(0, 2)
	var saved_ids: Array[int] = []
	saved_ids.assign(S.ids_of(saved))

	assert_true(session.try_end_hero_turn(saved_ids))

	assert_eq(session.battle.active_side, Side.ENEMY)
	assert_eq(session.turn, 1)
	var entries: Array = session.log.slice(1)
	var saved_entry: ManaSavedEntry = entries[0]
	assert_true(saved_entry is ManaSavedEntry)
	assert_eq(saved_entry.side, Side.HERO)
	assert_eq(S.ids_of(saved_entry.saved), saved_ids)
	var started: TurnStartedEntry = entries[1]
	assert_true(started is TurnStartedEntry)
	assert_eq(started.side, Side.ENEMY)
	assert_eq(started.turn, 1)
	assert_eq(S.ids_of(started.drawn), S.ids_of(session.battle.enemy.available_mana))


func test_passing_the_end_turn_operation_twice_does_nothing_and_returns_false_the_second_time() -> void:
	var session: BattleSession = _create()
	assert_true(session.try_end_hero_turn([]))
	var before: String = S.snapshot(session.battle)
	var log_count: int = session.log.size()

	# 2回目は敵の手番なので、敵のターンを終えてしまわない。
	assert_false(session.try_end_hero_turn([]))

	assert_eq(S.snapshot(session.battle), before)
	assert_eq(session.log.size(), log_count)


func test_an_illegal_save_specification_does_nothing_and_returns_false() -> void:
	var session: BattleSession = _create()
	var ids: Array[int] = []
	ids.assign(S.ids_of(session.battle.hero.available_mana))
	var before: String = S.snapshot(session.battle)

	# プール上限（2）を超える。
	assert_false(session.try_end_hero_turn(ids))
	# 同じマナの重複。
	assert_false(session.try_end_hero_turn([ids[0], ids[0]] as Array[int]))
	# 使えるマナにない。
	assert_false(session.try_end_hero_turn([999] as Array[int]))

	assert_eq(S.snapshot(session.battle), before)
	assert_eq(session.log.size(), 1)


func test_resaving_carried_mana_does_nothing_and_returns_false() -> void:
	var session: BattleSession = _create()
	session.try_end_hero_turn([session.battle.hero.available_mana[0].id] as Array[int])
	while session.battle.active_side == Side.ENEMY:
		session.step_enemy()

	var carried: Mana = session.battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.is_carried)[0]

	assert_false(session.try_end_hero_turn([carried.id] as Array[int]))
	assert_eq(session.battle.active_side, Side.HERO)


func test_the_enemys_turn_advances_one_step_at_a_time_and_the_turn_number_advances_when_back_to_the_heros_turn() -> void:
	var session: BattleSession = _create()
	session.try_end_hero_turn([session.battle.hero.available_mana[0].id] as Array[int])

	var played: EnemyStepResult = session.step_enemy()
	assert_eq(played.kind, EnemyStepResult.PLAYED)
	assert_same(played.record.used, enemy_red_damage6)
	assert_eq(session.battle.active_side, Side.ENEMY)
	assert_eq(session.turn, 1)

	assert_eq(session.step_enemy().kind, EnemyStepResult.TURN_ENDED)
	assert_eq(session.battle.active_side, Side.HERO)
	assert_eq(session.turn, 2)

	var started: TurnStartedEntry = _entries_of(session, TurnStartedEntry).back()
	assert_eq(started.side, Side.HERO)
	assert_eq(started.turn, 2)
	var carried: Array = session.battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.is_carried)
	var drawn: Array = session.battle.hero.available_mana.filter(func(m: Mana) -> bool: return not m.is_carried)
	assert_eq(S.ids_of(started.carried), S.ids_of(carried))
	assert_eq(S.ids_of(started.drawn), S.ids_of(drawn))


func test_the_enemys_use_is_recorded_in_the_same_form_as_the_heros() -> void:
	var session: BattleSession = _create()
	session.try_end_hero_turn([])
	var log_count: int = session.log.size()

	session.step_enemy()

	var entries: Array = session.log.slice(log_count)
	var played: PlayedEntry = entries[0]
	assert_true(played is PlayedEntry)
	assert_eq(played.side, Side.ENEMY)
	assert_same(played.used, enemy_red_damage6)
	_assert_vitals(entries[1], Side.HERO, S.HP, S.HP - 6, 0, 0)


func test_the_use_record_holds_the_result_of_the_bodys_direct_damage() -> void:
	# 赤1でバリア4だけを得る（直接ダメージを与えない）カード。敵の6ダメージのうち4をバリアが吸収し、2がHPに通る。
	var cost: Array[int] = [CostSlot.RED]
	var barrier4 := CardInstance.new(10, CardDefinition.create("test_red1_barrier4", "赤1・バリア4", CardKind.DEFENSE, CardStyle.COMMON, cost,
		S.ActionEffect.new(func(c: EffectContext) -> void: c.gain_barrier(4))), false)
	var hand_cards: Array[Playable] = [barrier4, S.red1_damage6]
	var session: BattleSession = _create(_hero(hand_cards))
	session.try_play_hero(PlayRequest.new(barrier4.id, [session.battle.hero.available_mana[0].id] as Array[int]))
	session.try_end_hero_turn([])
	var log_count: int = session.log.size()

	session.step_enemy()

	# 直接ダメージのない使用の結果は空。
	var hero_played: Array = _entries_of(session, PlayedEntry).slice(0, 1)
	assert_eq(hero_played.size(), 1)
	assert_same(hero_played[0].used, barrier4)
	assert_true(hero_played[0].body_damage.is_empty())
	var enemy_played: PlayedEntry = session.log[log_count]
	assert_true(enemy_played is PlayedEntry)
	assert_eq(enemy_played.side, Side.ENEMY)
	assert_eq(enemy_played.body_damage.size(), 1)
	assert_true(enemy_played.body_damage[0].equals(DamageResult.new(4, 2, 0)))


func test_the_enemys_turn_is_not_advanced_on_the_heros_turn() -> void:
	var session: BattleSession = _create()

	assert_eq(session.step_enemy().kind, EnemyStepResult.FAILED)
	assert_eq(session.log.size(), 1)


func test_the_exceeding_of_the_enemys_play_limit_is_reported_as_a_failure_without_changing_state() -> void:
	var free: EnemyAction = EnemyAction.create("test_enemy.free", CardKind.SUPPORT, [], S.DamageAndBarrierEffect.new(0, 0))
	var session: BattleSession = _create(null, _enemy(S.HP, free), AlwaysStrategy.new(PlayRequest.new(free.id, [] as Array[int])))
	session.try_end_hero_turn([])
	for i in EnemyTurn.MAX_PLAYS_PER_TURN:
		session.step_enemy()

	var before: String = S.snapshot(session.battle)
	var log_count: int = session.log.size()

	assert_eq(session.step_enemy().kind, EnemyStepResult.FAILED)
	assert_eq(S.snapshot(session.battle), before)
	assert_eq(session.log.size(), log_count)


func test_the_grant_and_disappearance_of_a_pending_effect_and_the_expiry_of_barrier_are_recorded() -> void:
	# 赤1でバリア8を得て、持ち主の次の自ターン開始で失効する待機効果を付けるカード。
	var cost: Array[int] = [CostSlot.RED]
	var source := CardInstance.new(10, CardDefinition.create("test_red1_pending", "赤1・待機効果", CardKind.SUPPORT, CardStyle.COMMON, cost,
		P.PendingSourceEffect.new("test_pending", 8, func() -> PendingEffect: return P.TestPending.new("test_pending"))), false)
	var hand_cards: Array[Playable] = [source, S.red2_damage14]
	var session: BattleSession = _create(_hero(hand_cards))

	session.try_play_hero(PlayRequest.new(source.id, [session.battle.hero.available_mana[0].id] as Array[int]))

	assert_eq(session.battle.hero.pending_effects.size(), 1)
	var effect: PendingEffect = session.battle.hero.pending_effects[0]
	assert_true(_has_vitals(session.log, Side.HERO, S.HP, S.HP, 0, 8))
	var added: PendingEffectAddedEntry = session.log.back()
	assert_true(added is PendingEffectAddedEntry)
	assert_eq(added.owner_side, Side.HERO)
	assert_same(added.effect, effect)

	session.try_end_hero_turn([])
	session.step_enemy()
	var log_count: int = session.log.size()
	session.step_enemy()

	# 英雄の自ターン開始で、旧バリア（敵の6ダメージを吸収した残りの2）と待機効果が消える。
	var entries: Array = session.log.slice(log_count)
	var started: Array = _entries_of(session, TurnStartedEntry, log_count)
	assert_eq(started.size(), 1)
	assert_eq(started[0].side, Side.HERO)
	assert_true(_has_vitals(entries, Side.HERO, S.HP, S.HP, 2, 0))
	var removed: Array = _entries_of(session, PendingEffectRemovedEntry, log_count)
	assert_eq(removed.size(), 1)
	assert_eq(removed[0].owner_side, Side.HERO)
	assert_same(removed[0].effect, effect)


func test_the_decision_is_recorded_and_operations_after_it_return_false() -> void:
	var session: BattleSession = _create(null, _enemy(6))

	assert_true(session.try_play_hero(_red_card(session)))

	assert_eq(session.battle.winner, Side.HERO)
	var ended: BattleEndedEntry = session.log.back()
	assert_true(ended is BattleEndedEntry)
	assert_eq(ended.winner, Side.HERO)
	var two: Array[int] = []
	two.assign(S.ids_of(session.battle.hero.available_mana.slice(0, 2)))
	assert_false(session.try_play_hero(PlayRequest.new(S.red2_damage14.id, two)))
	assert_false(session.try_end_hero_turn([]))
	assert_eq(session.step_enemy().kind, EnemyStepResult.FAILED)
