extends GutTest
## 王の号令（同一王ターン内で防御カード使用後、最初の攻撃カードを使用するとバリア2獲得。1自ターン1回。補助を挟んでも発動。攻撃→防御だけでは発動しない）。

const T = preload("res://test/unit/content/content_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

var _king: EnemyDefinition = EnemyCatalog.first_king


func _card(id: String) -> Playable:
	for playable in _king.setup.playables:
		if (playable as CardInstance).definition.id == id:
			return playable
	return null


func _command() -> RoyalCommandTrait:
	return _king.setup.traits[0] as RoyalCommandTrait


## 王の自ターンの途中（王の手札・特性、使えるマナは当ターン抽選分）。英雄のHPは100。
func _king_turn(available: Array) -> Battle:
	return T.enemy_turn(_king, available, 100)


func test_after_a_defense_card_an_attack_card_gains_barrier_2() -> void:
	var battle: Battle = _king_turn([ManaColor.BLUE, ManaColor.RED])

	C.play(battle, _card("ward"), [ManaColor.BLUE])
	assert_eq(_command().state_of(battle.enemy), RoyalCommandState.READY)
	C.play(battle, _card("slash"), [ManaColor.RED])

	assert_eq(battle.enemy.barrier, 4 + 2)
	var last: PlayRecord = battle.enemy.turn_record.plays[battle.enemy.turn_record.plays.size() - 1]
	assert_eq(last.triggered.size(), 1)
	assert_same(last.triggered[0], _command())
	assert_eq(_command().state_of(battle.enemy), RoyalCommandState.TRIGGERED)


func test_a_defense_card_after_an_attack_card_alone_does_not_trigger_it() -> void:
	var battle: Battle = _king_turn([ManaColor.RED, ManaColor.BLUE])

	assert_eq(_command().state_of(battle.enemy), RoyalCommandState.WAITING)
	C.play(battle, _card("slash"), [ManaColor.RED])
	C.play(battle, _card("basic_defense"), [ManaColor.BLUE])

	assert_eq(battle.enemy.barrier, 3)
	for play in battle.enemy.turn_record.plays:
		assert_eq(play.triggered.size(), 0)
	assert_eq(_command().state_of(battle.enemy), RoyalCommandState.READY)


func test_it_triggers_even_with_a_support_card_between_the_defense_and_the_attack() -> void:
	var battle: Battle = _king_turn([ManaColor.BLUE, ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.RED])

	C.play(battle, _card("basic_defense"), [ManaColor.BLUE])
	C.play(battle, _card("amplify"), [ManaColor.YELLOW, ManaColor.YELLOW])
	C.play(battle, _card("slash"), [ManaColor.RED])

	# 号令は補助を挟んでも発動する。増幅はバリアを対象にしないので、斬撃のダメージだけが5×1.5＝7.5→7になる。
	assert_eq(battle.enemy.barrier, 3 + 2)
	assert_eq(battle.hero.hp, 100 - 7)


func test_once_per_own_turn_it_does_not_trigger_on_an_attack_after_a_second_defense() -> void:
	var battle: Battle = _king_turn([ManaColor.BLUE, ManaColor.RED, ManaColor.BLUE, ManaColor.RED, ManaColor.RED])

	C.play(battle, _card("ward"), [ManaColor.BLUE])
	C.play(battle, _card("slash"), [ManaColor.RED])
	C.play(battle, _card("basic_defense"), [ManaColor.BLUE])
	C.play(battle, _card("heavy_blow"), [ManaColor.RED, ManaColor.RED])

	assert_eq(battle.enemy.barrier, 4 + 2 + 3)
	var triggered_plays: int = battle.enemy.turn_record.plays.filter(func(p: PlayRecord) -> bool: return p.triggered.size() > 0).size()
	assert_eq(triggered_plays, 1)


func test_an_attack_after_an_attack_and_a_defense_triggers() -> void:
	var battle: Battle = _king_turn([ManaColor.RED, ManaColor.BLUE, ManaColor.RED, ManaColor.RED])

	C.play(battle, _card("slash"), [ManaColor.RED])
	C.play(battle, _card("ward"), [ManaColor.BLUE])
	C.play(battle, _card("heavy_blow"), [ManaColor.RED, ManaColor.RED])

	assert_eq(battle.enemy.barrier, 4 + 2)
	var last: PlayRecord = battle.enemy.turn_record.plays[battle.enemy.turn_record.plays.size() - 1]
	assert_eq(last.triggered.size(), 1)


func test_it_can_trigger_again_in_the_next_own_turn() -> void:
	var battle: Battle = _king_turn([ManaColor.BLUE, ManaColor.RED])
	C.play(battle, _card("ward"), [ManaColor.BLUE])
	C.play(battle, _card("slash"), [ManaColor.RED])

	# 英雄の自ターンを挟み、王の次の自ターンは履歴が消えて号令待ちに戻る。
	battle.end_turn([])
	battle.end_turn([])

	assert_eq(battle.active_side, Side.ENEMY)
	assert_eq(_command().state_of(battle.enemy), RoyalCommandState.WAITING)


func test_if_an_attack_card_decides_the_battle_the_command_is_not_resolved() -> void:
	var hand: Array[Playable] = _king.setup.playables
	var builder := Builder.new()
	builder.active_side = Side.ENEMY
	builder.hero = Builder.CombatantState.new({"hp": 5})
	builder.enemy = Builder.CombatantState.new({"hand": hand, "traits": _king.setup.traits, "available": [ManaColor.BLUE, ManaColor.RED]})
	var battle: Battle = builder.build()

	C.play(battle, _card("ward"), [ManaColor.BLUE])
	C.play(battle, _card("slash"), [ManaColor.RED])

	assert_eq(battle.winner, Side.ENEMY)
	assert_eq(battle.enemy.barrier, 4)


func test_the_barrier_gained_must_be_at_least_1() -> void:
	assert_null(RoyalCommandTrait.create(0))
	assert_null(RoyalCommandTrait.create(-1))
	assert_push_error_count(2)
