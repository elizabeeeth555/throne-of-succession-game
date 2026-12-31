extends GutTest
## 代償（結界代償・ライフ代替）を、カード使用の画面から選べる（M4-SIM-002）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

var _used: Array[PlayRequest] = []


func before_each() -> void:
	_used.clear()


func _card(id: String) -> CardInstance:
	return CardInstance.new(1, SimulationPool.all_cards().filter(func(d: CardDefinition) -> bool: return d.id == id)[0], false)


func _open(battle: Battle, card: CardInstance) -> PlayDialog:
	var dialog := PlayDialog.create(battle, card, func(request: PlayRequest) -> void: _used.append(request), func() -> void: pass)
	add_child_autofree(dialog)
	return dialog


func _buttons(dialog: PlayDialog, slot: int) -> Array:
	var section: Node = dialog.find_child("PaymentSlots", true, false).get_child(slot)
	return section.find_child("Options", true, false).get_children()


func _kinds(dialog: PlayDialog, slot: int) -> Array[ManaKind]:
	return dialog._selection.choices_for(slot)


func test_a_barrier_substitute_is_offered_per_slot_only_while_the_barrier_suffices() -> void:
	var card := _card("sim_ward_cannon")
	var rich := C.versus([card], [ManaColor.RED, ManaColor.BLUE], {"barrier": 4})
	var dialog := _open(rich, card)
	for slot in 2:
		assert_true(_kinds(dialog, slot).any(func(k: ManaKind) -> bool: return k.substitute == SubstitutePayment.BARRIER))

	var poor := C.versus([card], [ManaColor.RED, ManaColor.BLUE], {"barrier": 0})
	var poor_dialog := _open(poor, card)
	for slot in 2:
		assert_false(_kinds(poor_dialog, slot).any(func(k: ManaKind) -> bool: return k.substitute != SubstitutePayment.NONE))


func test_choosing_the_substitute_builds_a_request_with_the_marker_and_uses_it() -> void:
	var card := _card("sim_ward_cannon")
	var battle := C.versus([card], [ManaColor.RED], {"barrier": 4})
	var dialog := _open(battle, card)
	var red_slot: Array[ManaKind] = _kinds(dialog, 0)
	var any_slot: Array[ManaKind] = _kinds(dialog, 1)
	# 赤枠は赤マナで、任意枠はバリアで払う。
	dialog._on_slot_pressed(red_slot.find_custom(func(k: ManaKind) -> bool: return k.substitute == SubstitutePayment.NONE), 0)
	dialog._on_slot_pressed(any_slot.find_custom(func(k: ManaKind) -> bool: return k.substitute == SubstitutePayment.BARRIER), 1)

	var request := dialog.complete_request()
	assert_not_null(request)
	assert_eq(request.payment[1], SubstitutePayment.BARRIER_ID)
	assert_true(battle.can_play(request))
	var use_button := dialog.find_child("ConfirmButton", true, false) as Button
	assert_false(use_button.disabled)
	use_button.pressed.emit()
	assert_eq(_used.size(), 1)


func test_the_substitute_choice_is_labelled_for_the_player() -> void:
	var kind := ManaKind.substituted_by(SubstitutePayment.LIFE)
	assert_eq(GameText.mana_kind(kind), "ライフで払う（ライフ2）")
	assert_eq(GameText.mana_kind(ManaKind.substituted_by(SubstitutePayment.BARRIER)), "バリアで払う（バリア2）")
	var button := ManaChoiceButton.create()
	add_child_autofree(button)
	button.show_kind(kind, true)
	assert_eq(button.tooltip_text, "ライフで払う（ライフ2）")


func test_a_cost_reduced_card_shows_and_asks_for_the_reduced_slots() -> void:
	var card := _card("sim_thirst_strike")
	var battle := C.versus([card], [ManaColor.RED], {"hp": 15})
	var dialog := _open(battle, card)

	assert_eq(dialog._selection.slot_count(), 1)
	assert_eq(dialog.find_child("PaymentSlots", true, false).get_child_count(), 1)


func test_the_hand_card_view_shows_the_current_cost() -> void:
	var card := _card("sim_thirst_strike")
	var view := CardView.create()
	add_child_autofree(view)
	view.show_card(card, false, true, -1, [CostSlot.RED] as Array[int])
	assert_eq(view.find_child("CostOrbs", true, false).get_child_count(), 1)
	view.show_card(card, false, true)
	assert_eq(view.find_child("CostOrbs", true, false).get_child_count(), 3)
