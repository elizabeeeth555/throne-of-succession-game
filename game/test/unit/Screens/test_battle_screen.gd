extends GutTest
## 戦闘画面（シーン）。常駐ノードの更新（手札の部品の使い回し・選択状態の保持）・状態の反映・入力の受付・決着の通知が1回だけであること・通常戦と王戦が通しで動くこと。

var _finished: Array = []
var _abandoned: int = 0
var _suspended: int = 0


func _make(enemy: EnemyDefinition, seed_value: int = 777) -> BattleScreen:
	_finished.clear()
	_abandoned = 0
	_suspended = 0
	var hero: Hero = HeroSelection.generate(HeroLoadout.looks, 1).candidates[0]
	var run := RunState.start(hero, HeroLoadout.kit(hero.style), EnemyRoster.encounters, 12345)
	while run.phase != RunPhase.BATTLE:
		run.move_to(run.choices[0].id, EnemyRoster.encounters)
		if run.phase != RunPhase.BATTLE:
			run.finish_event()
	var setup := run.create_hero_setup(CardCatalog.get_definition)
	var screen := BattleScreen.create(
		setup,
		RunState.MAX_HP,
		run.hero.style,
		enemy,
		seed_value,
		func(battle: Battle) -> void: _finished.append(battle),
		func() -> void: _abandoned += 1,
		func() -> void: _suspended += 1)
	add_child_autofree(screen)
	return screen


func _node(screen: Node, node_name: String) -> Node:
	return screen.find_child(node_name, true, false)


func _text(screen: Node, node_name: String) -> String:
	return (_node(screen, node_name) as Label).text


func _hand(screen: Node) -> Array:
	return _node(screen, "HandContainer").get_children()


## 使えるカードを1枚、先頭の支払いで使う。使えたら true。
func _play_one(screen: BattleScreen) -> bool:
	var battle: Battle = screen._battle()
	for card in battle.hero.playables:
		if battle.hero.is_used(card.key):
			continue
		var options := PaymentOptions.options_for(battle, card.key)
		if options.is_empty():
			continue
		var selection := PaymentSelection.create(card.key, options)
		for slot in selection.slot_count():
			if selection.selected_kind(slot) == null:
				selection.select(slot, selection.choices_for(slot)[0])
		if not selection.is_complete():
			continue
		screen._play_hero(selection.to_request())
		return true
	return false


func _end_turn(screen: BattleScreen) -> void:
	var none: Array[int] = []
	screen._end_hero_turn(none)


## 敵ターンを間合いを待たずに最後まで進める（タイマーの発火を直接呼ぶ）。
func _run_enemy_turn(screen: BattleScreen) -> void:
	var guard := 0
	while screen._enemy_running and guard < 50:
		screen._on_enemy_timer_timeout()
		guard += 1
	screen._render()


## 決着まで自動で進める。ターン数の上限に達したら false。
func _play_through(screen: BattleScreen) -> bool:
	for turn in 80:
		if screen._battle().is_over():
			return true
		while _play_one(screen):
			pass
		if screen._battle().is_over():
			break
		_end_turn(screen)
		_run_enemy_turn(screen)
	return screen._battle().is_over()


func test_initial_display_reflects_the_battle() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var battle: Battle = screen._battle()
	assert_eq(_text(screen, "EnemyNameLabel"), EnemyCatalog.soot_blade_sentry.name)
	assert_eq(_text(screen, "EnemyHpLabel"), "HP %d / %d" % [battle.enemy.hp, EnemyCatalog.soot_blade_sentry.setup.hp])
	assert_eq(_text(screen, "TurnLabel"), "ターン 1")
	assert_eq(_text(screen, "SeedLabel"), "乱数の種 777")
	assert_eq(_text(screen, "TurnIndicatorLabel"), "あなたの手番")
	assert_eq(_hand(screen).size(), 5)
	assert_false((_node(screen, "EndTurnButton") as Button).disabled)
	assert_false((_node(screen, "ResultOverlay") as Control).visible)
	assert_false((_node(screen, "EnemyErrorBanner") as Control).visible)


func test_the_special_bag_row_is_hidden_for_a_plain_bag_and_shows_white_bomb_and_enhancements() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var row := _node(screen, "SpecialBagRow") as Control
	assert_false(row.visible)

	var bag: ManaBag = screen._battle().hero.bag
	assert_true(bag.replace_at(0, BagToken.whitened(bag.tokens()[0])))
	assert_true(bag.replace_at(1, BagToken.bombed(bag.tokens()[1], false)))
	assert_true(bag.replace_at(2, BagToken.normal(BagToken.face(bag.tokens()[2]), ManaEnhancement.ATTACK)))
	screen._render()

	assert_true(row.visible)
	assert_eq(_node(screen, "SpecialBagOrbs").get_child_count(), 2, "白と爆弾が1個ずつ")
	assert_eq(_text(screen, "SpecialBagCountLabel"), "強化1")


func test_enemy_playables_are_shown_with_one_part_each() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var enemy_row := _node(screen, "EnemyPlayables")
	assert_eq(enemy_row.get_child_count(), screen._battle().enemy.playables.size())


func test_king_battle_shows_the_trait_panel() -> void:
	var normal := _make(EnemyCatalog.soot_blade_sentry)
	assert_false((_node(normal, "TraitPanel") as Control).visible)
	var king := _make(EnemyCatalog.first_king)
	assert_true((_node(king, "TraitPanel") as Control).visible)
	assert_eq(_node(king, "TraitList").get_child_count(), screen_trait_count(king))


func screen_trait_count(screen: BattleScreen) -> int:
	return screen._battle().enemy.traits.size()


func test_playing_a_card_reuses_the_hand_nodes_and_marks_it_used() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var before := _hand(screen)
	assert_true(_play_one(screen))
	screen._render()
	var after := _hand(screen)
	assert_eq(after.size(), before.size())
	for i in before.size():
		assert_same(after[i], before[i], "手札%d枚目の部品は作り直さない" % i)

	var used := 0
	for view in after:
		if (view.find_child("UsedLabel", true, false) as Label).visible:
			used += 1
	assert_eq(used, 1)


func test_persistent_nodes_survive_a_whole_turn() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var names := ["EnemyHpBar", "HeroHpBar", "HandContainer", "EndTurnButton", "EnemyMana", "AvailableOrbs", "PoolOrbs", "ResultOverlay"]
	var nodes: Array = []
	for node_name in names:
		nodes.append(_node(screen, node_name))

	var child_count := screen.get_child_count()
	_play_one(screen)
	_end_turn(screen)
	_run_enemy_turn(screen)
	for i in names.size():
		assert_same(_node(screen, names[i]), nodes[i], "%s は常駐ノード" % names[i])
	assert_eq(screen.get_child_count(), child_count, "画面直下のノードは増減しない")


func test_hand_card_is_disabled_when_it_cannot_be_played_and_enabled_otherwise() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var battle: Battle = screen._battle()
	var views := _hand(screen)
	for i in views.size():
		var card: CardInstance = battle.hero.playables[i]
		var can_play := not PaymentOptions.options_for(battle, card.key).is_empty()
		assert_eq((views[i] as Button).disabled, not can_play, "手札%d枚目" % i)


func test_input_is_blocked_during_the_enemy_turn() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	_end_turn(screen)
	assert_true(screen._enemy_running)
	screen._render()
	assert_true((_node(screen, "EndTurnButton") as Button).disabled)
	assert_true((_node(screen, "MenuButton") as Button).disabled)
	assert_eq(_text(screen, "TurnIndicatorLabel"), "敵の手番")
	for view in _hand(screen):
		assert_true((view as Button).disabled)

	_run_enemy_turn(screen)
	if not screen._battle().is_over():
		assert_false((_node(screen, "EndTurnButton") as Button).disabled)
		assert_eq(_text(screen, "TurnIndicatorLabel"), "あなたの手番")


func test_pressing_a_card_opens_the_play_dialog_once_and_blocks_input() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var playable: Button = null
	for view in _hand(screen):
		if not (view as Button).disabled:
			playable = view
			break
	assert_not_null(playable)
	playable.pressed.emit()
	assert_not_null(screen._play_dialog)
	var dialog: PlayDialog = screen._play_dialog
	playable.pressed.emit()
	assert_same(screen._play_dialog, dialog, "開いている間は二重に開かない")
	assert_false(screen._accepts_hero_input())
	screen._render()
	assert_true((_node(screen, "EndTurnButton") as Button).disabled, "カード使用の画面を開いている間はターン終了できない")


func test_end_turn_with_nothing_to_save_goes_straight_to_the_enemy_turn() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	# 使えるマナを全部使い切る（保存の候補が無い状態にする）。
	while _play_one(screen):
		pass
	screen._on_end_turn_pressed()
	if screen._modal == null:
		assert_true(screen._enemy_running or screen._battle().is_over())
	else:
		assert_true(screen._modal is SaveDialog)


func test_enemy_error_banner_shows_the_message_and_keeps_the_menu_available() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	screen._enemy_error = "テスト用のエラー"
	screen._render()
	var banner := _node(screen, "EnemyErrorBanner") as Control
	assert_true(banner.visible)
	assert_string_contains(_text(screen, "ErrorMessageLabel"), "テスト用のエラー")
	assert_false((_node(screen, "MenuButton") as Button).disabled)
	assert_true((_node(screen, "EndTurnButton") as Button).disabled)


func test_abandon_button_asks_for_retire_confirmation() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	screen._enemy_error = "テスト用のエラー"
	screen._render()
	(_node(screen, "AbandonButton") as Button).pressed.emit()
	assert_true(screen._modal is RunMenu)
	assert_eq(_abandoned, 0, "確認を経るまでは通知しない")


func test_menu_button_opens_run_menu_and_suspend_notifies_once() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	(_node(screen, "MenuButton") as Button).pressed.emit()
	assert_true(screen._modal is RunMenu)
	screen._leave(screen._suspend)
	screen._leave(screen._suspend)
	assert_eq(_suspended, 1)
	screen._render()
	assert_true((_node(screen, "MenuButton") as Button).disabled)


func test_log_button_opens_the_log_dialog_once() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var log_button := _node(screen, "LogButton") as Button
	log_button.pressed.emit()
	var dialog := screen._log_dialog
	assert_not_null(dialog)
	log_button.pressed.emit()
	assert_same(screen._log_dialog, dialog)
	await get_tree().process_frame
	screen._close_log()
	assert_null(screen._log_dialog)


func test_normal_battle_runs_through_and_notifies_the_result_once() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	assert_true(_play_through(screen), "通常戦が決着する")
	screen._render()
	var overlay := _node(screen, "ResultOverlay") as Control
	assert_true(overlay.visible)
	var won: bool = screen._battle().winner == Side.HERO
	assert_eq(_text(screen, "ResultTitleLabel"), "勝利" if won else "敗北")
	assert_eq(_text(screen, "TurnIndicatorLabel"), "勝利" if won else "敗北")
	assert_eq((_node(screen, "NextButton") as Button).text, "マップへ戻る" if won else "ランを終える")
	assert_true((_node(screen, "EndTurnButton") as Button).disabled)
	var next := _node(screen, "NextButton") as Button
	next.pressed.emit()
	next.pressed.emit()
	assert_eq(_finished.size(), 1)
	assert_same(_finished[0], screen._battle())


func test_king_battle_runs_through() -> void:
	var screen := _make(EnemyCatalog.first_king)
	assert_true(_play_through(screen), "王戦が決着する")
	screen._render()
	assert_true((_node(screen, "ResultOverlay") as Control).visible)
	(_node(screen, "NextButton") as Button).pressed.emit()
	assert_eq(_finished.size(), 1)


func test_elite_battles_show_the_trait_with_its_state_even_on_the_hero_turn_and_run_through() -> void:
	for definition in [EnemyCatalog.black_glass_guard, EnemyCatalog.ash_bell_priest]:
		var screen := _make(definition)
		var battle: Battle = screen._battle()

		assert_eq(battle.active_side, Side.HERO)
		assert_true((_node(screen, "TraitPanel") as Control).visible, definition.name)
		assert_eq(_node(screen, "TraitList").get_child_count(), 1)
		var state_label := _node(screen, "TraitList").find_child("StateLabel", true, false) as Label
		assert_true(state_label.visible, definition.name)
		assert_true(state_label.text.begins_with("状態："))

		assert_true(_play_through(screen), "%sとの戦闘が決着する" % definition.name)
		screen._render()
		assert_true((_node(screen, "ResultOverlay") as Control).visible)


func test_the_priest_state_shows_the_charge_and_the_removed_barrier() -> void:
	var screen := _make(EnemyCatalog.ash_bell_priest)

	var state_label := _node(screen, "TraitList").find_child("StateLabel", true, false) as Label

	assert_eq(state_label.text, "状態：蓄力0／3　削られたバリア0／20")


func test_result_overlay_blocks_the_menu_and_keeps_the_log_reachable() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	assert_true(_play_through(screen))
	screen._render()
	assert_true((_node(screen, "MenuButton") as Button).disabled)
	(_node(screen, "ResultLogButton") as Button).pressed.emit()
	assert_not_null(screen._log_dialog)
	await get_tree().process_frame
	screen._close_log()


func test_bag_rows_show_remaining_counts() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var bag: ManaBag = screen._battle().hero.bag
	assert_eq(_text(screen, "BagTotalLabel"), "%d / %d" % [bag.remaining_count(), bag.refill_composition.size()])
	assert_eq(_text(screen, "RedBagCountLabel"), str(bag.count_of(ManaColor.RED)))
	var red_orbs := _node(screen, "RedBagOrbs")
	assert_eq(red_orbs.get_child_count(), bag.refill_composition.count(ManaColor.RED))


func test_pending_effect_chips_follow_the_hero_effects() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var chips := _node(screen, "HeroEffectChips") as PendingEffectChips
	assert_eq(chips.get_child_count(), screen._battle().hero.pending_effects.size())
	# 補助カードを使うと待機効果が付くので、チップが1つ増える。
	for card in screen._battle().hero.playables:
		if card.kind == CardKind.SUPPORT and not PaymentOptions.options_for(screen._battle(), card.key).is_empty():
			var selection := PaymentSelection.create(card.key, PaymentOptions.options_for(screen._battle(), card.key))
			for slot in selection.slot_count():
				selection.select(slot, selection.choices_for(slot)[0])
			screen._play_hero(selection.to_request())
			break
	screen._render()
	assert_eq(chips.get_child_count(), screen._battle().hero.pending_effects.size())
	assert_gt(chips.get_child_count(), 0)


func test_dev_panel_exists_in_debug_builds_and_f3_toggles_it() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	if not OS.is_debug_build():
		assert_null(screen._dev_panel)
		return
	assert_not_null(screen._dev_panel)
	var lines := _node(screen, "Lines")
	var labels := lines.get_children()
	screen._render()
	assert_eq(lines.get_children(), labels, "開発用パネルの行も使い回す")


## 英雄の手札を指定した戦闘画面（袋は赤・青・黄を3個ずつ。9個すべて引く）。
func _make_with_hand(hand: Array[Playable]) -> BattleScreen:
	var bag: Array[int] = [ManaColor.RED, ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE, ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW]
	var setup := CombatantSetup.new(40, hand, bag, 9, 2)
	var screen := BattleScreen.create(setup, 40, CardStyle.POWER, EnemyCatalog.soot_blade_sentry, 777,
		func(_battle: Battle) -> void: pass, func() -> void: pass, func() -> void: pass)
	add_child_autofree(screen)
	return screen


func _five(first: CardInstance) -> Array[Playable]:
	var hand: Array[Playable] = [first]
	for i in 4:
		hand.append(CardInstance.new(100 + i, CardCatalog.basic_attack))
	return hand


func _open_card(screen: BattleScreen, card: CardInstance) -> PlayDialog:
	screen._open_play_dialog(card)
	return screen._play_dialog


func test_a_card_that_needs_a_choice_is_chosen_in_the_same_dialog_and_plays_with_the_chosen_extra_payment() -> void:
	var tenjin := CardInstance.new(1, CardCatalog.tenjin)
	var screen := _make_with_hand(_five(tenjin))
	var battle: Battle = screen._battle()
	var before_hp: int = battle.enemy.hp + battle.enemy.barrier

	var dialog := _open_card(screen, tenjin)
	assert_not_null(dialog)
	assert_false(screen._accepts_hero_input())
	assert_eq(battle.enemy.hp + battle.enemy.barrier, before_hp)
	# 支払い（赤2）は1通りなので選んであり、同じ画面に追加の支払いの選択が出ている（初期は未選択）。
	var extra: Node = dialog.find_child("ExtraSection", true, false)
	assert_true(extra.visible)
	extra.find_child("Options", true, false).get_child(0).pressed.emit()
	(dialog.find_child("ConfirmButton", true, false) as Button).pressed.emit()
	(dialog.find_child("ConfirmButton", true, false) as Button).pressed.emit()

	assert_null(screen._play_dialog)
	assert_true(battle.hero.is_used(tenjin.key))
	assert_eq(battle.hero.turn_record.plays.size(), 1, "二重に押しても1回だけ解決する")
	assert_eq(battle.hero.turn_record.plays[0].paid.size(), 3)
	# 追加1個で18ダメージ（敵のバリアの分も含めた削った量）。
	assert_eq(before_hp - (battle.enemy.hp + battle.enemy.barrier), 18)


func test_cancelling_the_play_dialog_changes_nothing_and_accepts_input_again() -> void:
	var tenjin := CardInstance.new(1, CardCatalog.tenjin)
	var screen := _make_with_hand(_five(tenjin))
	var battle: Battle = screen._battle()
	var dialog := _open_card(screen, tenjin)

	(dialog.find_child("CancelButton", true, false) as Button).pressed.emit()

	assert_null(screen._play_dialog)
	assert_false(battle.hero.is_used(tenjin.key))
	assert_true(screen._accepts_hero_input())


func test_a_card_without_a_choice_is_played_from_the_dialog() -> void:
	var slash := CardInstance.new(1, CardCatalog.slash)
	var screen := _make_with_hand(_five(slash))
	var battle: Battle = screen._battle()
	var dialog := _open_card(screen, slash)

	assert_false((dialog.find_child("ConfirmButton", true, false) as Button).disabled)
	(dialog.find_child("ConfirmButton", true, false) as Button).pressed.emit()

	assert_null(screen._play_dialog)
	assert_true(battle.hero.is_used(slash.key))


func test_the_hero_panel_shows_the_inscription() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var label := _node(screen, "HeroInscriptionLabel") as Label
	assert_true(label.text.begins_with("刻印"))
	assert_eq(label.tooltip_text, label.text, "長い文は指したときの詳細で読める")


func test_available_mana_has_a_hover_detail_and_new_mana_arrives_with_a_short_movement() -> void:
	var screen := _make(EnemyCatalog.soot_blade_sentry)
	var orbs := _node(screen, "AvailableOrbs").get_children().filter(func(n: Node) -> bool: return n is ManaOrb)
	assert_gt(orbs.size(), 0)
	var mana: Mana = screen._battle().hero.available_mana[0]
	assert_eq((orbs[0] as ManaOrb).tooltip_text, GameText.mana(mana))
	assert_eq((orbs[0] as ManaOrb).mouse_filter, Control.MOUSE_FILTER_PASS)
	assert_true((orbs[0] as ManaOrb).is_arriving(), "引いたマナは短い移動演出で入る")
	# 状態が変わらずに描き直しても、同じマナには演出をかけ直さない。
	(orbs[0] as ManaOrb)._arrival = 0.0
	screen._render()
	assert_false((orbs[0] as ManaOrb).is_arriving())



# --- 戦闘シミュレーション（M4-SIM-001） ---

func _make_simulation() -> BattleScreen:
	_finished.clear()
	_abandoned = 0
	_suspended = 0
	var screen := BattleScreen.create_simulation(
		555,
		func() -> void: _finished.append("rematch"),
		func() -> void: _finished.append("exit"))
	add_child_autofree(screen)
	return screen


func test_simulation_starts_with_the_five_main_cards_and_the_simulation_enemy_hp() -> void:
	var screen := _make_simulation()

	assert_eq(_hand(screen).size(), 5)
	assert_eq(screen._battle().enemy.hp, 75)
	assert_eq(screen._battle().hero.hp, 40)


func test_simulation_result_offers_rematch_and_menu_once_and_never_the_main_run_wording() -> void:
	var screen := _make_simulation()
	screen._battle().enemy.hp = 0
	screen._battle().winner = Side.HERO
	screen._render()

	assert_eq((_node(screen, "NextButton") as Button).text, "再戦")
	assert_true((_node(screen, "ResultMenuButton") as Button).visible)
	screen._on_next_pressed()
	screen._on_next_pressed()
	screen._on_result_menu_pressed()

	assert_eq(_finished, ["rematch"])


func test_simulation_hand_cards_show_remaining_uses_and_main_run_cards_do_not() -> void:
	var screen := _make_simulation()
	var rule := screen._session.hand_rule as UsageCountHandRule
	var first := screen._battle().hero.playables[0]
	var label := (_hand(screen)[0] as Node).find_child("UsesLabel", true, false) as Label

	assert_true(label.visible)
	assert_eq(label.text, "残り%d回" % rule.remaining_uses(first.key))

	var main := _make(EnemyCatalog.soot_blade_sentry)
	assert_false(((_hand(main)[0] as Node).find_child("UsesLabel", true, false) as Label).visible)


func test_circulation_simulation_shows_the_queue_and_refills_the_hand_when_a_card_is_played() -> void:
	var screen := BattleScreen.create_simulation(555, Callable(), Callable(), 3)
	add_child_autofree(screen)
	var panel := _node(screen, "QueuePanel") as Control
	var label := _node(screen, "QueueLabel") as Label

	assert_eq(_hand(screen).size(), 3)
	assert_true(panel.visible)
	assert_string_contains(label.text, "斬撃")
	var rule := screen._session.hand_rule as CirculationHandRule
	var played_key: Variant = null
	for card in screen._battle().hero.playables:
		var options: Array[PaymentOption] = PaymentOptions.options_for(screen._battle(), card.key)
		if not options.is_empty():
			played_key = card.key
			assert_true(screen._session.try_play_hero(PlayRequest.new(card.key, options[0].payment, null, [] as Array[int], {}, options[0].paid_colors)))
			break
	assert_not_null(played_key)
	screen._render()
	assert_eq(_hand(screen).size(), 3)
	assert_eq(rule.upcoming(1)[0].key, 5)


func test_count_simulation_and_main_run_do_not_show_the_queue() -> void:
	var screen := _make_simulation()
	assert_false((_node(screen, "QueuePanel") as Control).visible)
