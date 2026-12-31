extends GutTest
## 3流派プール検証（M4-SIM-002）の画面：開始画面の流派選択・戦闘画面（手札3枚・デッキの順番・未実装の表示・反撃値）・デッキ確認・再戦。

var _events: Array = []


func _node(screen: Node, node_name: String) -> Node:
	return screen.find_child(node_name, true, false)


func _hand(screen: Node) -> Array:
	return _node(screen, "HandContainer").get_children()


func _pool_screen(style: int, seed_value: int = 555) -> BattleScreen:
	_events.clear()
	var screen := BattleScreen.create_pool_simulation(
		seed_value, style,
		func() -> void: _events.append("rematch"),
		func() -> void: _events.append("exit"))
	add_child_autofree(screen)
	return screen


# --- 開始画面 ---

func test_setup_screen_offers_the_three_styles_and_reports_the_chosen_one_once() -> void:
	var started: Array = []
	var screen := SimulationSetupScreen.create(
		func(hand_size: int) -> void: started.append("hand%d" % hand_size),
		func() -> void: started.append("back"),
		func(style: int) -> void: started.append(style))
	add_child_autofree(screen)

	assert_eq((_node(screen, "PowerPoolButton") as Button).text, "プール検証：力")
	assert_eq((_node(screen, "GuardPoolButton") as Button).text, "プール検証：護")
	assert_eq((_node(screen, "TechniquePoolButton") as Button).text, "プール検証：技")
	(_node(screen, "GuardPoolButton") as Button).pressed.emit()
	(_node(screen, "PowerPoolButton") as Button).pressed.emit()

	assert_eq(started, [CardStyle.GUARD])


func test_setup_screen_keeps_the_existing_modes() -> void:
	var started: Array = []
	var screen := SimulationSetupScreen.create(
		func(hand_size: int) -> void: started.append(hand_size),
		func() -> void: started.append("back"))
	add_child_autofree(screen)

	(_node(screen, "Circulation5Button") as Button).pressed.emit()
	(_node(screen, "TechniquePoolButton") as Button).pressed.emit()

	assert_eq(started, [5], "プール検証の通知先がなくても落ちない・既存の方式は変わらない")


# --- 戦闘画面 ---

func test_pool_battle_starts_with_three_cards_the_simulation_enemy_and_the_style_label() -> void:
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		var screen := _pool_screen(style)
		assert_eq(_hand(screen).size(), 3)
		assert_eq(screen._battle().enemy.hp, 75)
		assert_eq(screen._battle().hero.hp, 40)
		assert_string_contains((_node(screen, "HeroNameLabel") as Label).text, GameText.style(style))
		assert_true((_node(screen, "DeckButton") as Button).visible)
		assert_true((_node(screen, "QueuePanel") as Control).visible)


func test_other_simulation_modes_and_the_main_run_do_not_show_the_deck_button() -> void:
	var screen := BattleScreen.create_simulation(555, Callable(), Callable(), 3)
	add_child_autofree(screen)
	assert_false((_node(screen, "DeckButton") as Button).visible)


func test_queue_panel_shows_the_deck_top_and_the_pile_sizes_and_updates_after_a_play() -> void:
	var screen := _pool_screen(CardStyle.POWER)
	var rule := screen._session.hand_rule as WaitingQueueHandRule
	var label := _node(screen, "QueueLabel") as Label

	assert_string_contains(label.text, "デッキ7／済0")
	assert_string_contains(label.text, (rule.upcoming(1)[0] as CardInstance).definition.name)
	var played: bool = false
	for card in screen._battle().hero.playables:
		for option in PaymentOptions.options_for(screen._battle(), card.key):
			var request := PlayRequest.new(card.key, option.payment, null, [] as Array[int], {}, option.paid_colors)
			if screen._battle().choice_prompts(request).is_empty() and screen._session.try_play_hero(request):
				played = true
				break
		if played:
			break
	assert_true(played)
	screen._render()

	assert_string_contains(label.text, "デッキ6／済1")
	assert_eq(_hand(screen).size(), 3)


func test_no_card_in_the_hand_is_marked_unimplemented() -> void:
	for seed_value in range(1, 30):
		var screen := _pool_screen(CardStyle.TECHNIQUE, seed_value)
		for i in screen._battle().hero.playables.size():
			var effect_text := ((_hand(screen)[i] as Node).find_child("EffectLabel", true, false) as Label).text
			assert_false(effect_text.contains("未実装"))


func test_the_hand_shows_the_current_damage_of_the_color_count_cards_and_zero_cost_cards() -> void:
	var screen := _pool_screen(CardStyle.TECHNIQUE)
	var hero := screen._battle().hero
	var calc := CardInstance.new(90, SimulationPool.technique_cards.filter(func(d: CardDefinition) -> bool: return d.id == "sim_calc_strike")[0], false)
	var echo := CardInstance.new(91, SimulationPool.technique_cards.filter(func(d: CardDefinition) -> bool: return d.id == "sim_echo_card")[0], false)
	hero.add_playable(calc)
	hero.add_playable(echo)
	hero.column.mark_free(91)
	screen._render()

	var calc_view := _hand(screen)[3] as Node
	var echo_view := _hand(screen)[4] as Node
	assert_string_contains((calc_view.find_child("EffectLabel", true, false) as Label).text, "現在：4ダメージ")
	assert_string_contains((echo_view.find_child("EffectLabel", true, false) as Label).text, "このターンコスト0")
	assert_eq(echo_view.find_child("CostOrbs", true, false).get_child_count(), 0)


func test_deck_dialog_shows_the_paid_result_instead_of_the_printed_cost_for_used_cards() -> void:
	var column := CardColumn.create([] as Array[Playable])
	var strike := CardInstance.new(1, CardCatalog.power_strike, false)
	var free := CardInstance.new(2, SimulationPool.technique_cards.filter(func(d: CardDefinition) -> bool: return d.id == "sim_echo_card")[0], false)
	var white := CardInstance.new(3, CardCatalog.slash, false)
	column.set_payment(1, [ManaColor.RED, ManaColor.YELLOW] as Array[int], false)
	column.set_payment(2, [] as Array[int], true)
	column.set_payment(3, [] as Array[int], false)

	assert_eq(DeckOrderDialog.line_of(strike, 1, column), "1. 強撃（赤・黄）")
	assert_eq(DeckOrderDialog.line_of(free, 2, column), "2. 響き札（コスト0）")
	assert_eq(DeckOrderDialog.line_of(white, 3, column), "3. 斬撃（色なし）")
	assert_eq(DeckOrderDialog.line_of(strike, 1), "1. 強撃（赤＋任意）", "使用済みでない並びは印字のコスト")


func test_hero_info_shows_the_counter_only_while_it_is_held() -> void:
	var screen := _pool_screen(CardStyle.GUARD)
	var label := _node(screen, "HeroBarrierLabel") as Label
	assert_eq(label.text, "バリア 0")

	screen._battle().hero.barrier = 4
	screen._battle().hero.counter = 3
	screen._render()

	assert_eq(label.text, "バリア 4　反撃 3")


# --- デッキ確認 ---

func test_deck_dialog_lists_hand_deck_and_used_in_order() -> void:
	var screen := _pool_screen(CardStyle.TECHNIQUE, 3)
	screen._open_deck_dialog()
	var dialog := screen._modal as DeckOrderDialog
	assert_not_null(dialog)
	var rule := screen._session.hand_rule as WaitingQueueHandRule

	var deck_lines := (_node(dialog, "DeckLabel") as Label).text.split("\n")
	assert_eq(deck_lines.size(), 7)
	for i in 7:
		var card := rule.deck_cards()[i] as CardInstance
		assert_true(deck_lines[i].begins_with("%d. %s" % [i + 1, card.name]))
		assert_false(deck_lines[i].contains("未実装"))
	assert_eq((_node(dialog, "HandLabel") as Label).text.split("\n").size(), 3)
	assert_eq((_node(dialog, "UsedLabel") as Label).text, "なし")
	assert_eq((_node(dialog, "ExhaustedLabel") as Label).text, "なし")
	assert_string_contains((_node(dialog, "DeckHeadingLabel") as Label).text, "7枚")


func test_deck_dialog_shows_used_cards_in_use_order_and_closes_once() -> void:
	var screen := _pool_screen(CardStyle.POWER, 3)
	var hand: Array[Playable] = screen._battle().hero.playables.duplicate()
	var used: Array[String] = []
	for card in hand:
		for option in PaymentOptions.options_for(screen._battle(), card.key):
			var request := PlayRequest.new(card.key, option.payment, null, [] as Array[int], {}, option.paid_colors)
			if screen._battle().choice_prompts(request).is_empty() and screen._session.try_play_hero(request):
				used.append((card as CardInstance).name)
				break
	assert_gt(used.size(), 0)

	screen._open_deck_dialog()
	var dialog := screen._modal as DeckOrderDialog
	var used_lines := (_node(dialog, "UsedLabel") as Label).text.split("\n")
	assert_eq(used_lines.size(), used.size())
	for i in used.size():
		assert_true(used_lines[i].begins_with("%d. %s" % [i + 1, used[i]]))

	(_node(dialog, "CloseButton") as Button).pressed.emit()
	await get_tree().process_frame
	assert_null(screen._modal)


func test_deck_dialog_cannot_open_over_another_modal() -> void:
	var screen := _pool_screen(CardStyle.POWER)
	screen._open_menu()
	var menu: Control = screen._modal
	screen._open_deck_dialog()
	assert_eq(screen._modal, menu)


# --- 結果と再戦 ---

func test_result_offers_rematch_once_and_never_the_main_run_wording() -> void:
	var screen := _pool_screen(CardStyle.GUARD)
	screen._battle().enemy.hp = 0
	screen._battle().winner = Side.HERO
	screen._render()

	assert_eq((_node(screen, "NextButton") as Button).text, "再戦")
	screen._on_next_pressed()
	screen._on_next_pressed()

	assert_eq(_events, ["rematch"])


func test_a_rematch_seed_makes_a_new_deck_for_the_same_style() -> void:
	var first := BattleSimulation.create_pool_hero(CardStyle.POWER, 1)
	var second := BattleSimulation.create_pool_hero(CardStyle.POWER, 2)
	var names := func(built: Dictionary) -> Array: return (built["deck"] as Array).map(func(d: CardDefinition) -> String: return d.id)
	assert_ne(names.call(first), names.call(second))
	for definition: CardDefinition in second["deck"]:
		assert_eq(definition.style, CardStyle.POWER)
