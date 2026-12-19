extends GutTest
## 刻印工房画面（シーン）：条件の4択（再クリック解除）・同調の色指定・色の調整とキャンセル・効果2択・確定条件を満たすまで無効・完了後は通知。

const R = preload("res://test/unit/core/run/run_test_support.gd")

var _conditions: Array = []
var _effects: Array = []


func _at_workshop(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	while true:
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == MapNodeKind.INSCRIPTION_WORKSHOP:
				node = candidate
		R.move_next(run, node.id.lane)
		if node.kind == MapNodeKind.INSCRIPTION_WORKSHOP:
			run.begin_inscription_workshop(InscriptionCatalog.workshop_pool())
			return run
		R.clear(run)
	return run


func _make(run: RunState) -> InscriptionWorkshopScreen:
	_conditions.clear()
	_effects.clear()
	var screen := InscriptionWorkshopScreen.create(
		run,
		func(condition: String, color: Variant) -> void: _conditions.append([condition, color]),
		func(effect: String) -> void: _effects.append(effect),
		Callable(), Callable(), 0.0)
	add_child_autofree(screen)
	return screen


func _button(screen: Node, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func _with_attunement_candidate() -> RunState:
	for seed_value in range(1, 200):
		var run := _at_workshop(seed_value)
		run.inscription = Inscription.new(InscriptionCatalog.ENSEMBLE, null, InscriptionCatalog.PURSUIT)
		run.inscription_offer = null
		run.begin_inscription_workshop(InscriptionCatalog.workshop_pool())
		if run.inscription_offer.conditions[1] == InscriptionCatalog.ATTUNEMENT:
			return run
	return null


func test_only_the_workshop_with_an_offer_makes_a_screen() -> void:
	assert_null(InscriptionWorkshopScreen.create(R.start(), Callable(), Callable(), Callable(), Callable()))
	assert_push_error("刻印工房中のランが指定されていません。")


func test_nothing_can_be_confirmed_before_choosing_and_choosing_toggles() -> void:
	var screen := _make(_at_workshop())
	assert_true(_button(screen, "ConfirmButton").disabled)
	_button(screen, "ConditionButton0").pressed.emit()
	assert_false(_button(screen, "ConfirmButton").disabled)
	_button(screen, "ConditionButton0").pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled)


func test_keeping_the_current_condition_is_a_fourth_choice() -> void:
	var run := _at_workshop()
	var screen := _make(run)
	_button(screen, "KeepButton").pressed.emit()
	assert_false(_button(screen, "ConfirmButton").disabled)
	_button(screen, "ConfirmButton").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	assert_eq(_conditions, [[InscriptionCatalog.ATTUNEMENT, null]])


func test_a_colourless_condition_confirms_without_a_colour() -> void:
	var run := _at_workshop()
	var screen := _make(run)
	_button(screen, "ConditionButton2").pressed.emit()
	assert_false((screen.find_child("ColorRow", true, false) as Control).visible)
	_button(screen, "ConfirmButton").pressed.emit()
	assert_eq(_conditions, [[run.inscription_offer.conditions[2], null]])


func test_a_new_attunement_needs_a_colour_before_confirming() -> void:
	var run := _with_attunement_candidate()
	assert_not_null(run)
	var screen := _make(run)
	_button(screen, "ConditionButton1").pressed.emit()
	assert_true((screen.find_child("ColorRow", true, false) as Control).visible)
	assert_true(_button(screen, "ConfirmButton").disabled)
	_button(screen, "BlueButton").pressed.emit()
	assert_false(_button(screen, "ConfirmButton").disabled)
	_button(screen, "BlueButton").pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled)
	_button(screen, "YellowButton").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	assert_eq(_conditions, [[InscriptionCatalog.ATTUNEMENT, ManaColor.YELLOW]])


func test_only_the_kept_attunement_can_adjust_its_colour_and_cancel_keeps_it() -> void:
	var screen := _make(_at_workshop())
	assert_false(_button(screen, "AdjustButton").visible)
	_button(screen, "ConditionButton0").pressed.emit()
	assert_false(_button(screen, "AdjustButton").visible)
	_button(screen, "KeepButton").pressed.emit()
	assert_true(_button(screen, "AdjustButton").visible)
	assert_false((screen.find_child("ColorRow", true, false) as Control).visible)
	_button(screen, "AdjustButton").pressed.emit()
	assert_true((screen.find_child("ColorRow", true, false) as Control).visible)
	_button(screen, "BlueButton").pressed.emit()
	_button(screen, "BlueButton").pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled, "色を外すと確定できない")
	_button(screen, "AdjustButton").pressed.emit()
	assert_false(_button(screen, "ConfirmButton").disabled)
	_button(screen, "ConfirmButton").pressed.emit()
	assert_eq(_conditions, [[InscriptionCatalog.ATTUNEMENT, null]], "調整をやめれば色は維持（指定なし）")


func test_adjusting_the_colour_reports_the_new_colour() -> void:
	var screen := _make(_at_workshop())
	_button(screen, "KeepButton").pressed.emit()
	_button(screen, "AdjustButton").pressed.emit()
	_button(screen, "BlueButton").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	assert_eq(_conditions, [[InscriptionCatalog.ATTUNEMENT, ManaColor.BLUE]])


func test_the_effect_stage_always_exchanges_for_one_of_two() -> void:
	var run := _at_workshop()
	run.choose_inscription_condition(InscriptionCatalog.workshop_pool(), run.inscription_offer.conditions[0])
	var screen := _make(run)
	assert_false((screen.find_child("ConditionPanel", true, false) as Control).visible)
	assert_true(_button(screen, "ConfirmButton").disabled)
	_button(screen, "EffectButton1").pressed.emit()
	_button(screen, "EffectButton1").pressed.emit()
	assert_true(_button(screen, "ConfirmButton").disabled)
	_button(screen, "EffectButton0").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	_button(screen, "ConfirmButton").pressed.emit()
	assert_eq(_effects, [run.inscription_offer.effects[0]])
	assert_eq(_conditions.size(), 0)
	assert_false((screen.find_child("EffectPanel", true, false) as Control).visible, "完成時は新刻印のみ表示")
	assert_string_contains((screen.find_child("CurrentLabel", true, false) as Label).text, InscriptionText.effect_text(run.inscription_offer.effects[0]))


func test_a_selected_condition_shows_the_common_selection_look() -> void:
	var screen := _make(_at_workshop())
	var button := _button(screen, "ConditionButton0")
	button.pressed.emit()
	assert_eq(button.theme_type_variation, ChoiceState.SELECTED)
	assert_true((button.find_child("TickBadge", true, false) as Control).visible)
	assert_false(ChoiceState.is_dimmed(_button(screen, "ConditionButton1")))
	button.pressed.emit()
	assert_eq(button.theme_type_variation, ChoiceState.NORMAL)
