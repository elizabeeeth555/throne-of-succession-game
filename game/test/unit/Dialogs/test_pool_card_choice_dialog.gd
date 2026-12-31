extends GutTest
## カードを選ぶ選択（整列・底送り・サーチ。M4-SIM-002）を、カード使用の画面から選べる。選び終えるまで使用は押せず、選んだ順が要求の選択になる。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")

const R := ManaColor.RED
const B := ManaColor.BLUE
const Y := ManaColor.YELLOW
const F := "sim_heavy_blow"

var _used: Array[PlayRequest] = []


func before_each() -> void:
	_used.clear()


func _def(id: String) -> CardDefinition:
	for definition in SimulationPool.all_cards():
		if definition.id == id:
			return definition
	return null


func _env(ids: Array, available: Array) -> Dictionary:
	var deck: Array[Playable] = []
	for i in ids.size():
		deck.append(CardInstance.new(i + 1, _def(ids[i]), false))
	var rule := WaitingQueueHandRule.create(deck, 3)
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hand": rule.initial_hand(), "available": available})
	builder.enemy = Builder.CombatantState.new({})
	builder.random = S.ScriptedRandom.new()
	var battle := builder.build()
	rule.on_battle_started(battle)
	return {"battle": battle, "rule": rule}


func _open(env: Dictionary, key: int) -> PlayDialog:
	var battle: Battle = env["battle"]
	var dialog := PlayDialog.create(battle, battle.hero.find_playable(key) as CardInstance, func(request: PlayRequest) -> void: _used.append(request), func() -> void: pass)
	add_child_autofree(dialog)
	return dialog


func _section(dialog: PlayDialog) -> CardChoiceSection:
	return dialog.find_child("PromptSections", true, false).get_child(0) as CardChoiceSection


func _buttons(dialog: PlayDialog) -> Array:
	return _section(dialog).find_child("Options", true, false).get_children()


func _confirm(dialog: PlayDialog) -> Button:
	return dialog.find_child("ConfirmButton", true, false) as Button


func test_reorder_waits_until_every_top_card_is_picked_and_returns_the_pressed_order() -> void:
	var env := _env(["sim_three_read", F, F, F, F, F], [Y, B])
	var dialog := _open(env, 1)
	assert_eq(_buttons(dialog).size(), 3)
	assert_true(_confirm(dialog).disabled, "並べ終えるまで使用は押せない")

	# ボタンはデッキの上から [4,5,6] の順。6→4→5 の順に押す。
	(_buttons(dialog)[2] as Button).pressed.emit()
	(_buttons(dialog)[0] as Button).pressed.emit()
	assert_true(_confirm(dialog).disabled)
	(_buttons(dialog)[1] as Button).pressed.emit()

	assert_false(_confirm(dialog).disabled)
	assert_eq(dialog.complete_request().choice, [6, 4, 5])
	assert_string_contains((_buttons(dialog)[2] as Button).text, "1．")
	assert_string_contains((_buttons(dialog)[0] as Button).text, "2．")
	_confirm(dialog).pressed.emit()
	assert_eq(_used.size(), 1)
	assert_eq(_used[0].choice, [6, 4, 5])


func test_pressing_a_picked_card_again_takes_it_back() -> void:
	var env := _env(["sim_three_read", F, F, F, F, F], [Y, B])
	var dialog := _open(env, 1)
	(_buttons(dialog)[0] as Button).pressed.emit()
	(_buttons(dialog)[1] as Button).pressed.emit()
	(_buttons(dialog)[0] as Button).pressed.emit()
	(_buttons(dialog)[2] as Button).pressed.emit()
	(_buttons(dialog)[0] as Button).pressed.emit()

	assert_eq(dialog.complete_request().choice, [5, 6, 4], "外したカードは押し直した順の最後になる")


func test_send_to_bottom_with_a_single_used_card_is_chosen_automatically() -> void:
	var env := _env(["slash", "sim_cycle_card", F, F, F, F], [R, B])
	var battle: Battle = env["battle"]
	assert_true(battle.play(PlayRequest.new(1, S.ids(battle, [R]))).is_ok())
	(env["rule"] as WaitingQueueHandRule).on_hero_played(battle, 1)

	var dialog := _open(env, 2)

	assert_eq(_buttons(dialog).size(), 1)
	assert_false(_confirm(dialog).disabled)
	assert_eq(dialog.complete_request().choice, [1])


func test_search_picks_two_and_replaces_the_oldest_pick_when_a_third_is_pressed() -> void:
	var env := _env(["sim_search", F, F, F, F, F, F], [Y, B])
	var dialog := _open(env, 1)
	assert_eq(_buttons(dialog).size(), 4)
	(_buttons(dialog)[0] as Button).pressed.emit()
	assert_true(_confirm(dialog).disabled)
	(_buttons(dialog)[1] as Button).pressed.emit()
	assert_eq(dialog.complete_request().choice, [4, 5])

	(_buttons(dialog)[3] as Button).pressed.emit()

	assert_eq(dialog.complete_request().choice, [5, 7])


func test_a_free_card_shows_no_cost_orbs_in_the_detail() -> void:
	var env := _env(["sim_draw_ward", "sim_echo_card", F, F, F, F], [Y])
	var battle: Battle = env["battle"]
	assert_true(battle.play(PlayRequest.new(1, S.ids(battle, [Y]))).is_ok())
	(env["rule"] as WaitingQueueHandRule).on_hero_played(battle, 1)

	var dialog := _open(env, 2)

	assert_eq(dialog.find_child("CostOrbs", true, false).get_child_count(), 0, "このターンコスト0")
	assert_not_null(dialog.complete_request(), "支払いなしで使える（底送りは1枚だけなので選択済み）")


func test_card_choice_prompt_texts_exist_for_every_new_kind() -> void:
	for kind in [ChoicePromptKind.REORDER_DECK_TOP, ChoicePromptKind.SEND_USED_TO_BOTTOM, ChoicePromptKind.SEARCH_DECK]:
		assert_ne(GameText.choice_prompt(kind), "")
