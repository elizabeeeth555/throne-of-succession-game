extends GutTest
## 戦闘ログの記録を画面に出す文にする。見出し（ターンの区切り・決着）かどうかも確かめる。


func _side_name(side: int) -> String:
	return "英雄" if side == Side.HERO else "敵"


func _format(entry: BattleLogEntry) -> Dictionary:
	return LogText.format(entry, _side_name)


func test_turn_started_is_a_heading_with_the_drawn_mana() -> void:
	var carried: Array[Mana] = []
	var drawn: Array[Mana] = [Mana.new(1, ManaColor.RED), Mana.new(2, ManaColor.BLUE)]

	var line := _format(TurnStartedEntry.new(Side.HERO, 1, carried, drawn))

	assert_eq(line["text"], "ターン1　英雄の手番　引いた：赤・青")
	assert_true(line["is_heading"])


func test_turn_started_lists_carried_mana_only_when_there_is_some() -> void:
	var carried: Array[Mana] = [Mana.new(5, ManaColor.YELLOW, true)]
	var drawn: Array[Mana] = [Mana.new(1, ManaColor.RED)]

	var line := _format(TurnStartedEntry.new(Side.ENEMY, 2, carried, drawn))

	assert_eq(line["text"], "ターン2　敵の手番　引いた：赤　持越：黄（持越）")


func test_played_names_the_card_the_payment_and_each_damage() -> void:
	var card := CardInstance.new(1, CardCatalog.slash, false)
	var paid: Array[Mana] = [Mana.new(1, ManaColor.RED)]
	var damage: Array[DamageResult] = [DamageResult.new(2, 3, 0), DamageResult.new(0, 4, 1)]

	var line := _format(PlayedEntry.new(Side.HERO, card, paid, damage))

	assert_eq(line["text"], "英雄：斬撃（支払い：赤）　→ バリアで2吸収・HPに3／HPに4・1無効")
	assert_false(line["is_heading"])


func test_played_without_direct_damage_has_no_damage_part() -> void:
	var card := CardInstance.new(1, CardCatalog.ward, false)
	var paid: Array[Mana] = [Mana.new(1, ManaColor.BLUE)]
	var none: Array[DamageResult] = []

	assert_eq(_format(PlayedEntry.new(Side.HERO, card, paid, none))["text"], "英雄：結界（支払い：青）")


func test_trait_triggered_names_the_trait() -> void:
	var line := _format(TraitTriggeredEntry.new(Side.ENEMY, RoyalCommandTrait.create(2)))

	assert_eq(line["text"], "敵の「王の号令」が発動")


func test_vitals_changed_shows_only_the_values_that_changed() -> void:
	assert_eq(_format(VitalsChangedEntry.new(Side.HERO, 40, 34, 0, 0))["text"], "英雄　HP 40→34")
	assert_eq(_format(VitalsChangedEntry.new(Side.ENEMY, 23, 23, 3, 0))["text"], "敵　バリア 3→0")
	assert_eq(_format(VitalsChangedEntry.new(Side.ENEMY, 23, 20, 3, 0))["text"], "敵　HP 23→20、バリア 3→0")


func test_pending_effect_added_and_removed() -> void:
	var effect := AmplifyPending.new(150)

	assert_eq(_format(PendingEffectAddedEntry.new(Side.HERO, effect))["text"], "英雄に待機効果「増幅」（持ち主の次の自ターン終了まで）")
	assert_eq(_format(PendingEffectRemovedEntry.new(Side.HERO, effect))["text"], "英雄の待機効果「増幅」が消えた")


func test_mana_saved_lists_the_saved_mana() -> void:
	var saved: Array[Mana] = [Mana.new(2, ManaColor.BLUE)]
	var none: Array[Mana] = []

	assert_eq(_format(ManaSavedEntry.new(Side.HERO, saved))["text"], "英雄が自ターンを終えた（保存：青）")
	assert_eq(_format(ManaSavedEntry.new(Side.HERO, none))["text"], "英雄が自ターンを終えた（保存：なし）")


func test_battle_ended_is_a_heading() -> void:
	var line := _format(BattleEndedEntry.new(Side.ENEMY))

	assert_eq(line["text"], "決着：敵の勝利")
	assert_true(line["is_heading"])


func test_a_real_battle_log_can_be_formatted_end_to_end() -> void:
	var enemy := EnemyCatalog.soot_blade_sentry
	var hero := CombatantSetup.new(40, [CardInstance.new(1, CardCatalog.basic_attack, false)] as Array[Playable], [ManaColor.RED, ManaColor.RED, ManaColor.RED] as Array[int], 3, 2)
	var session := BattleSession.create(hero, enemy.setup, enemy.strategy, 11)
	var options := PaymentOptions.options_for(session.battle, 1)
	assert_false(options.is_empty())
	assert_true(session.try_play_hero(PlayRequest.new(1, options[0].payment)))

	for entry in session.log:
		var line := _format(entry)
		assert_ne(line["text"], "", "ログの文は空にならない：%s" % str(entry))

	assert_true(_format(session.log[0])["is_heading"])
