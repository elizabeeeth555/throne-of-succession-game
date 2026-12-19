extends GutTest
## マップ画面（シーン）。マスの置き場所への配置と状態の反映・移動確認・イベント画面・メニュー・押下の通知が1回だけであること。

var _entered: Array = []
var _passed: int = 0
var _suspended: int = 0
var _retired: int = 0


func _new_run() -> RunState:
	var hero: Hero = HeroSelection.generate(HeroLoadout.looks, 1).candidates[0]
	return RunState.start(hero, HeroLoadout.kit(hero.style), EnemyRoster.encounters, 12345)


## 先頭の選択肢を選んで進める（戦闘は勝利、戦闘以外は通過）。
func _advance(run: RunState, steps: int) -> void:
	for i in steps:
		run.move_to(run.choices[0].id, EnemyRoster.encounters)
		if run.phase == RunPhase.BATTLE:
			run.finish_battle_hp(30, 0)
			run.skip_reward()
		else:
			run.finish_event()


func _make(run: RunState) -> MapScreen:
	_entered.clear()
	_passed = 0
	_suspended = 0
	_retired = 0
	var screen := MapScreen.create(
		run,
		func(id: MapNodeId) -> void: _entered.append(id),
		func() -> void: _passed += 1,
		func() -> void: _suspended += 1,
		func() -> void: _retired += 1,
		func(first_id: int, second_id: int) -> String: return run.swap_cards(first_id, second_id))
	add_child_autofree(screen)
	return screen


func _button(screen: MapScreen, id: MapNodeId) -> MapNodeButton:
	var slot := screen.find_child("Slot_%02d_%d" % [id.row, id.lane], true, false)
	return slot.get_child(0) as MapNodeButton


func _find(screen: Node, type_name: String) -> Node:
	for child in screen.get_children():
		if child.get_class() == type_name or (child.get_script() != null and child.get_script().get_global_name() == type_name):
			return child
	return null


func test_every_map_node_is_placed_in_its_slot() -> void:
	var run := _new_run()
	var screen := _make(run)
	for node in run.map.nodes:
		assert_not_null(_button(screen, node.id), "マス %s" % node.id)
	var count := 0
	for slot in (screen.find_child("Slots", true, false) as Node).get_children():
		count += slot.get_child_count()
	assert_eq(count, run.map.nodes.size())


func test_node_states_are_reflected() -> void:
	var run := _new_run()
	_advance(run, 3)
	var screen := _make(run)
	var choice_ids: Array = run.choices.map(func(n: MapNode) -> MapNodeId: return n.id)
	for node in run.map.nodes:
		var button := _button(screen, node.id)
		var is_choice: bool = choice_ids.any(func(id: MapNodeId) -> bool: return id.equals(node.id))
		var is_king: bool = node.kind == MapNodeKind.KING_BATTLE
		assert_eq(button.disabled, not is_choice and not is_king, "押せるのは選べるマスと王のマス（閲覧）だけ：%s" % node.id)
		if run.current.equals(node.id):
			assert_eq(button.theme_type_variation, &"MapNodeButtonCurrent")
			assert_true((button.find_child("HereLabel", true, false) as Control).visible)
		elif is_choice:
			assert_eq(button.theme_type_variation, &"MapNodeButtonChoice")
		elif run.route.any(func(id: MapNodeId) -> bool: return id.equals(node.id)):
			assert_eq(button.theme_type_variation, &"MapNodeButtonVisited")
		elif run.is_closed(node.id):
			assert_eq(button.theme_type_variation, &"MapNodeButtonClosed")
		else:
			assert_eq(button.theme_type_variation, &"MapNodeButtonAhead")


func test_links_cover_every_connection_with_route_marked() -> void:
	var run := _new_run()
	_advance(run, 2)
	var screen := _make(run)
	var layer := screen.find_child("LinkLayer", true, false) as MapLinkLayer
	var expected := 0
	for node in run.map.nodes:
		expected += run.map.next_of(node.id).size()
	var links: Array = layer._links
	assert_eq(links.size(), expected)
	var routes := links.filter(func(l: Dictionary) -> bool: return l["kind"] == MapLinkLayer.Kind.ROUTE)
	assert_eq(routes.size(), run.route.size() - 1)
	var choices := links.filter(func(l: Dictionary) -> bool: return l["kind"] == MapLinkLayer.Kind.CHOICE)
	assert_eq(choices.size(), run.choices.size())


func test_header_and_hero_panel_show_run_state() -> void:
	var run := _new_run()
	_advance(run, 2)
	var screen := _make(run)
	assert_eq((screen.find_child("ProgressLabel", true, false) as Label).text, "進行 02 / 13")
	assert_eq((screen.find_child("HeroHpLabel", true, false) as Label).text, "HP %d / 40" % run.hp)
	var bar := screen.find_child("HeroHpBar", true, false) as ProgressBar
	assert_eq(bar.value, float(run.hp))
	assert_eq(bar.max_value, 40.0)
	assert_eq((screen.find_child("DefeatedLabel", true, false) as Label).text, "撃破 %d" % run.defeated)


func test_start_of_run_shows_before_departure() -> void:
	var screen := _make(_new_run())
	assert_eq((screen.find_child("ProgressLabel", true, false) as Label).text, "進行 出発前")


func test_choice_opens_detail_and_confirm_enters_once() -> void:
	var run := _new_run()
	_advance(run, 1)
	var screen := _make(run)
	var target := run.choices[0]
	_button(screen, target.id).pressed.emit()
	var dialog := _find(screen, "MapNodeDetailDialog") as MapNodeDetailDialog
	assert_not_null(dialog)
	assert_eq((dialog.find_child("TitleLabel", true, false) as Label).text, MapScreen._node_title(target))
	var confirm := dialog.find_child("ConfirmButton", true, false) as Button
	confirm.pressed.emit()
	confirm.pressed.emit()
	assert_eq(_entered.size(), 1)
	assert_true(_entered[0].equals(target.id))
	assert_true(confirm.disabled)


func test_detail_cancel_closes_without_entering() -> void:
	var run := _new_run()
	_advance(run, 1)
	var screen := _make(run)
	_button(screen, run.choices[0].id).pressed.emit()
	var dialog := _find(screen, "MapNodeDetailDialog") as MapNodeDetailDialog
	(dialog.find_child("CancelButton", true, false) as Button).pressed.emit()
	await wait_process_frames(2)
	assert_false(is_instance_valid(dialog))
	assert_eq(_entered.size(), 0)


func test_the_elite_confirmation_shows_the_enemy_name_without_the_substitute_note() -> void:
	var run := _new_run()
	var elite: MapNode = null
	while elite == null:
		for choice in run.choices:
			if choice.kind == MapNodeKind.ELITE_BATTLE:
				elite = choice
		if elite == null:
			_advance(run, 1)
	var screen := _make(run)

	_button(screen, elite.id).pressed.emit()

	var dialog := _find(screen, "MapNodeDetailDialog") as MapNodeDetailDialog
	var enemy_label := dialog.find_child("EnemyLabel", true, false) as Label
	assert_true(enemy_label.visible)
	assert_eq(enemy_label.text, "敵：%s" % EnemyRoster.name_of(elite.enemy))
	assert_true(["黒玻璃の近衛", "灰鐘の司祭"].has(EnemyRoster.name_of(elite.enemy)))
	assert_false((dialog.find_child("SubstituteNoteLabel", true, false) as Control).visible)


func test_elite_detail_shows_enemy_name_and_elite_label_on_node() -> void:
	var run := _new_run()
	var elite: MapNode = run.map.nodes.filter(func(n: MapNode) -> bool: return n.kind == MapNodeKind.ELITE_BATTLE)[0]
	var screen := _make(run)
	var label := _button(screen, elite.id).find_child("EliteNameLabel", true, false) as Label
	assert_true(label.visible)
	assert_eq(label.text, EnemyRoster.name_of(elite.enemy))
	# 通常戦のマスにはエリートの敵名は出ない。
	var normal: MapNode = run.map.nodes.filter(func(n: MapNode) -> bool: return n.kind == MapNodeKind.NORMAL_BATTLE)[0]
	assert_false((_button(screen, normal.id).find_child("EliteNameLabel", true, false) as Control).visible)


func test_event_phase_shows_event_dialog_and_pass_once() -> void:
	var run := _new_run()
	while run.phase != RunPhase.EVENT:
		_advance(run, 1)
		var event_choice: Array = run.choices.filter(func(n: MapNode) -> bool: return not n.is_battle())
		if not event_choice.is_empty():
			run.move_to(event_choice[0].id, EnemyRoster.encounters)
	var screen := _make(run)
	var layer := screen.find_child("DialogLayer", true, false) as Node
	assert_eq(layer.get_child_count(), 1)
	var pass_button := layer.get_child(0).find_child("PassButton", true, false) as Button
	pass_button.pressed.emit()
	pass_button.pressed.emit()
	assert_eq(_passed, 1)
	# イベント画面を出している間もメニューは暗幕より上にあり、選べるマスは出ない（押せるマスは無い）。
	var menu_button := screen.find_child("MenuButton", true, false) as Button
	assert_true(menu_button.get_index() > layer.get_index())


func test_no_dialog_while_choosing() -> void:
	var screen := _make(_new_run())
	assert_eq((screen.find_child("DialogLayer", true, false) as Node).get_child_count(), 0)


func test_menu_opens_only_once() -> void:
	var screen := _make(_new_run())
	var menu_button := screen.find_child("MenuButton", true, false) as Button
	menu_button.pressed.emit()
	menu_button.pressed.emit()
	var menus := screen.get_children().filter(func(c: Node) -> bool: return c is RunMenu)
	assert_eq(menus.size(), 1)


func _with_reserve(run: RunState) -> RunState:
	while run.reserve.size() < 2:
		if run.phase == RunPhase.MAP:
			run.move_to(run.choices[0].id, EnemyRoster.encounters)
		if run.phase == RunPhase.BATTLE:
			run.finish_battle_hp(30, 0, RewardCatalog.pool())
			if run.reward_offer.cards.is_empty():
				run.skip_reward()
			else:
				run.claim_reward(0)
		elif run.phase == RunPhase.EVENT:
			if run.is_card_event():
				run.skip_reward()
			else:
				run.finish_event()
	return run


func test_the_deck_button_opens_the_deck_dialog_and_closes_it() -> void:
	var screen := _make(_with_reserve(_new_run()))
	var button := screen.find_child("DeckButton", true, false) as Button
	assert_false(button.disabled)

	button.pressed.emit()
	var dialog := screen.find_child("DeckDialog", true, false) as DeckDialog
	assert_not_null(dialog)

	# 開いている間にもう一度押しても二重には開かない。
	button.pressed.emit()
	assert_eq(screen.find_children("DeckDialog", "", true, false).size(), 1)

	(dialog.find_child("CloseButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_null(screen.find_child("DeckDialog", true, false))


func test_the_deck_button_is_disabled_while_an_event_is_shown() -> void:
	var run := _new_run()
	while run.phase != RunPhase.EVENT:
		run.move_to(run.choices[0].id, EnemyRoster.encounters)
		if run.phase == RunPhase.BATTLE:
			run.finish_battle_hp(30, 0)
			run.skip_reward()
	var screen := _make(run)

	var button := screen.find_child("DeckButton", true, false) as Button
	assert_true(button.disabled)
	button.pressed.emit()
	assert_null(screen.find_child("DeckDialog", true, false))


func test_a_swap_in_the_dialog_updates_the_deck_line_and_the_next_battle_hand() -> void:
	var run := _with_reserve(_new_run())
	var screen := _make(run)
	var deck_label := screen.find_child("DeckLabel", true, false) as Label
	var before: String = deck_label.text
	var reserve_id: int = run.reserve[0].id
	var swapped_id: int = run.deck[0].id
	var reserve_name: String = CardCatalog.get_definition(run.reserve[0].card).name

	(screen.find_child("DeckButton", true, false) as Button).pressed.emit()
	var dialog := screen.find_child("DeckDialog", true, false) as DeckDialog
	dialog.button_of(reserve_id).pressed.emit()
	dialog.button_of(swapped_id).pressed.emit()

	assert_eq(run.deck[0].id, reserve_id)
	assert_ne(deck_label.text, before)
	assert_true(deck_label.text.begins_with("デッキ　%s" % reserve_name))

	# 次の戦闘の手札は編成順。
	while run.phase != RunPhase.BATTLE:
		run.move_to(run.choices[0].id, EnemyRoster.encounters)
		if run.phase == RunPhase.EVENT:
			run.finish_event()
	var setup := run.create_hero_setup(CardCatalog.get_definition)
	var battle := BattleScreen.create(setup, RunState.MAX_HP, run.hero.style, EnemyCatalog.for_battle(run.current_encounter.enemy).definition,
		run.current_encounter.seed_value, func(_b: Battle) -> void: pass, func() -> void: pass, func() -> void: pass)
	add_child_autofree(battle)
	var names: Array = battle.find_child("HandContainer", true, false).get_children().map(func(c: Node) -> String: return (c.find_child("NameLabel", true, false) as Label).text)
	assert_eq(names, run.deck.map(func(c: RunCard) -> String: return CardCatalog.get_definition(c.card).name + ("＋" if c.is_upgraded else "")).map(func(n: String) -> String: return n))


# --- M4-MAP-002：閲覧・カメラ・王情報 ---

func _king_node(run: RunState) -> MapNode:
	return run.map.nodes.filter(func(n: MapNode) -> bool: return n.kind == MapNodeKind.KING_BATTLE)[0]


func _map_view(screen: MapScreen) -> Control:
	return screen.find_child("MapView", true, false) as Control


func _slot_center_on_screen(screen: MapScreen, id: MapNodeId) -> Vector2:
	var slot := screen.find_child("Slot_%02d_%d" % [id.row, id.lane], true, false) as Control
	var view := _map_view(screen)
	return view.position + view.scale * MapScreen._center_of(slot)


func test_nodes_show_an_icon_and_keep_the_name_for_the_detail() -> void:
	var run := _new_run()
	var screen := _make(run)
	for node in run.map.nodes:
		var button := _button(screen, node.id)
		assert_eq(button.text, GameText.node_icon(node.kind))
		assert_eq(button.tooltip_text, MapNodeButton.node_text(node))


func test_hud_stays_outside_the_camera() -> void:
	var screen := _make(_new_run())
	var view := _map_view(screen)
	for hud_name in ["HeaderColumn", "ProgressLabel", "GoldLabel", "HeroPanel", "DeckButton", "CameraButton", "MenuButton"]:
		var hud := screen.find_child(hud_name, true, false) as Node
		assert_not_null(hud, hud_name)
		assert_false(view.is_ancestor_of(hud), "%s はカメラの外（固定）" % hud_name)
	assert_true(view.is_ancestor_of(screen.find_child("Slots", true, false)))
	assert_true(view.is_ancestor_of(screen.find_child("LinkLayer", true, false)))


func test_the_screen_opens_centered_on_the_current_node_at_max_zoom() -> void:
	var run := _new_run()
	_advance(run, 6)
	var screen := _make(run)
	assert_true(screen.is_focused())
	assert_almost_eq(screen.zoom(), screen.max_zoom, 0.001)
	var width: float = (screen.find_child("MapViewport", true, false) as Control).size.x
	assert_almost_eq(_slot_center_on_screen(screen, run.current).x, width / 2.0, 0.5)
	assert_eq((screen.find_child("CameraButton", true, false) as Button).text, "全体表示")


func test_the_camera_button_toggles_whole_view_and_current_focus() -> void:
	var run := _new_run()
	_advance(run, 6)
	var screen := _make(run)
	var button := screen.find_child("CameraButton", true, false) as Button
	button.pressed.emit()
	assert_false(screen.is_focused())
	assert_almost_eq(screen.zoom(), 1.0, 0.001)
	assert_eq(_map_view(screen).position, Vector2.ZERO)
	assert_eq(button.text, "現在地")
	button.pressed.emit()
	assert_true(screen.is_focused())
	assert_almost_eq(screen.zoom(), screen.max_zoom, 0.001)


func test_wheel_zooms_within_limits_and_the_button_returns_to_the_current_node() -> void:
	var run := _new_run()
	_advance(run, 6)
	var screen := _make(run)
	var viewport := screen.find_child("MapViewport", true, false) as Control
	screen.show_whole()

	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = Vector2(400, 300)
	viewport.gui_input.emit(wheel)
	assert_almost_eq(screen.zoom(), screen.zoom_step, 0.001, "中間倍率")
	assert_false(screen.is_focused())
	for i in 30:
		viewport.gui_input.emit(wheel)
	assert_almost_eq(screen.zoom(), screen.max_zoom, 0.001, "最大倍率で止まる")
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for i in 30:
		viewport.gui_input.emit(wheel)
	assert_almost_eq(screen.zoom(), 1.0, 0.001, "最小倍率（全体表示）で止まる")

	viewport.gui_input.emit(wheel)
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	viewport.gui_input.emit(wheel)
	var button := screen.find_child("CameraButton", true, false) as Button
	assert_eq(button.text, "現在地")
	button.pressed.emit()
	assert_true(screen.is_focused())
	assert_almost_eq(_slot_center_on_screen(screen, run.current).x, viewport.size.x / 2.0, 0.5)


func test_background_drag_pans_horizontally_within_the_map() -> void:
	var run := _new_run()
	_advance(run, 6)
	var screen := _make(run)
	var viewport := screen.find_child("MapViewport", true, false) as Control
	var view := _map_view(screen)
	var before := view.position

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	viewport.gui_input.emit(press)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.relative = Vector2(-40, 25)
	viewport.gui_input.emit(motion)
	assert_almost_eq(view.position.x, before.x - 40.0, 0.001)
	assert_almost_eq(view.position.y, before.y, 0.001, "縦には動かない")
	assert_false(screen.is_focused())
	assert_eq((screen.find_child("CameraButton", true, false) as Button).text, "現在地")

	# 端より外へは動かない。
	motion.relative = Vector2(100000, 0)
	viewport.gui_input.emit(motion)
	assert_almost_eq(view.position.x, 0.0, 0.001)
	motion.relative = Vector2(-100000, 0)
	viewport.gui_input.emit(motion)
	assert_almost_eq(view.position.x, viewport.size.x - view.size.x * screen.zoom(), 0.001)

	# 離した後は動かない。
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	viewport.gui_input.emit(release)
	var stopped := view.position
	motion.relative = Vector2(30, 0)
	viewport.gui_input.emit(motion)
	assert_eq(view.position, stopped)

	# 全体表示では横に動く余地がない。
	screen.show_whole()
	viewport.gui_input.emit(press)
	viewport.gui_input.emit(motion)
	assert_eq(view.position, Vector2.ZERO)


func test_the_king_node_is_viewable_even_in_the_whole_view_and_never_enters() -> void:
	var run := _new_run()
	var screen := _make(run)
	screen.show_whole()
	var king := _king_node(run)
	var button := _button(screen, king.id)
	assert_false(button.disabled, "王のマスは選べるマスでなくても押せる")

	button.pressed.emit()
	button.pressed.emit()
	var dialogs := screen.get_children().filter(func(c: Node) -> bool: return c is KingInfoDialog)
	assert_eq(dialogs.size(), 1, "二重には開かない")
	assert_eq(_entered.size(), 0, "王のマスから移動・戦闘開始しない")
	assert_null(_find(screen, "MapNodeDetailDialog"))

	var dialog := dialogs[0] as KingInfoDialog
	assert_eq((dialog.find_child("NameLabel", true, false) as Label).text, "初代王")
	var cards: Array = (dialog.find_child("DeckRow", true, false) as Node).get_children()
	assert_eq(cards.map(func(c: Node) -> String: return (c.find_child("NameLabel", true, false) as Label).text),
		["斬撃", "重撃", "結界", "基本防御", "増幅"])
	assert_true(cards.all(func(c: Node) -> bool: return (c as Button).disabled), "閲覧専用")
	assert_eq((dialog.find_child("CardUpgradeLabel", true, false) as Label).text, "カード強化　なし")
	assert_eq((dialog.find_child("BagLabel", true, false) as Label).text, "9個　赤3・青3・黄3")
	assert_eq((dialog.find_child("BagEnhancementLabel", true, false) as Label).text, "強化マナ　なし")
	assert_eq((dialog.find_child("InscriptionLabel", true, false) as Label).text, "なし")

	# HP・固有能力（王の号令）・抽選順は出さない。
	for label in dialog.find_children("*", "Label", true, false):
		var text: String = (label as Label).text
		assert_false(text.contains("HP"), text)
		assert_false(text.contains("48"), text)
		assert_false(text.contains("号令"), text)
		assert_false(text.contains("抽選"), text)

	(dialog.find_child("CloseButton", true, false) as Button).pressed.emit()
	await wait_process_frames(2)
	assert_false(is_instance_valid(dialog))
	button.pressed.emit()
	assert_eq(screen.get_children().filter(func(c: Node) -> bool: return c is KingInfoDialog).size(), 1, "閉じた後はまた開ける")


func test_the_king_deck_cards_are_view_only_and_not_dimmed() -> void:
	var run := _new_run()
	var screen := _make(run)
	_button(screen, _king_node(run).id).pressed.emit()
	var dialog := screen.get_children().filter(func(c: Node) -> bool: return c is KingInfoDialog)[0] as KingInfoDialog
	var cards: Array = (dialog.find_child("DeckRow", true, false) as Node).get_children()
	assert_false(cards.is_empty())
	for card in cards:
		assert_true((card as Button).disabled, "閲覧専用で押せない")
		assert_false(ChoiceState.is_dimmed(card as Control), "選択肢ではないので減光しない")
