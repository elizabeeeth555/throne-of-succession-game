extends GutTest
## 支払いの選択の状態（支払いは印字コスト順。実質1通りなら自動選択。複数の有意な候補なら選択。選択が揃うまで使用不可）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")

var red := ManaKind.new(ManaColor.RED, false)
var carried_red := ManaKind.new(ManaColor.RED, true)
var blue := ManaKind.new(ManaColor.BLUE, false)
var yellow := ManaKind.new(ManaColor.YELLOW, false)
var carried_yellow := ManaKind.new(ManaColor.YELLOW, true)


func _create(card: CardInstance, available: Array, carried: Array = []) -> Dictionary:
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"available": available, "carried": carried})
	var battle: Battle = builder.build()
	return {"battle": battle, "selection": PaymentSelection.create(card.id, PaymentOptions.options_for(battle, card.id))}


func _texts(kinds: Array[ManaKind]) -> Array:
	return kinds.map(func(k: ManaKind) -> String: return str(k))


func test_with_one_payment_every_slot_starts_selected() -> void:
	var created: Dictionary = _create(S.red1_damage6, [ManaColor.RED, ManaColor.RED, ManaColor.BLUE])
	var battle: Battle = created["battle"]
	var selection: PaymentSelection = created["selection"]

	assert_true(selection.is_complete())
	assert_true(selection.selected_kind(0).equals(red))
	assert_eq(selection.to_request().payment, [battle.hero.available_mana[0].id] as Array[int])


func test_with_several_payments_it_starts_unselected_and_is_not_complete_until_chosen() -> void:
	var selection: PaymentSelection = _create(S.red1_damage6, [ManaColor.RED], [ManaColor.RED])["selection"]

	assert_false(selection.is_complete())
	assert_null(selection.selected_kind(0))
	# 枠に出す種類は色の順、同じ色なら当ターン抽選分・持ち越し分の順。
	assert_eq(_texts(selection.choices_for(0)), _texts([red, carried_red]))
	assert_null(selection.to_request())
	assert_push_error_count(1)


func test_a_slot_with_a_single_kind_regardless_of_others_is_filled_automatically() -> void:
	# 黄＋任意に、当ターン抽選の黄・赤・青と持ち越しの赤。黄の枠は黄しかないので埋め、任意枠は赤・持越赤・青から選ぶ。
	var selection: PaymentSelection = _create(S.yellow_any_no_effect, [ManaColor.YELLOW, ManaColor.RED, ManaColor.BLUE], [ManaColor.RED])["selection"]

	assert_true(selection.selected_kind(0).equals(yellow))
	assert_null(selection.selected_kind(1))
	assert_eq(_texts(selection.choices_for(1)), _texts([red, carried_red, blue]))
	assert_false(selection.is_complete())


func test_choosing_every_slot_completes_it_and_builds_the_request_of_the_chosen_kinds() -> void:
	var created: Dictionary = _create(S.yellow_any_no_effect, [ManaColor.YELLOW, ManaColor.RED, ManaColor.BLUE])
	var battle: Battle = created["battle"]
	var selection: PaymentSelection = created["selection"]

	selection.select(1, blue)

	assert_true(selection.is_complete())
	var request: PlayRequest = selection.to_request()
	assert_eq(request.playable, S.yellow_any_no_effect.id)
	assert_eq(request.payment, [battle.hero.available_mana[0].id, battle.hero.available_mana[2].id] as Array[int])
	assert_null(request.choice)
	assert_true(battle.can_play(request))


func test_choosing_again_builds_the_request_of_the_last_chosen_kind() -> void:
	var created: Dictionary = _create(S.yellow_any_no_effect, [ManaColor.YELLOW, ManaColor.RED, ManaColor.BLUE])
	var battle: Battle = created["battle"]
	var selection: PaymentSelection = created["selection"]

	selection.select(1, blue)
	selection.select(1, red)

	assert_eq(selection.to_request().payment, [battle.hero.available_mana[0].id, battle.hero.available_mana[1].id] as Array[int])


func test_a_choice_that_no_longer_fits_another_slot_clears_that_slots_selection() -> void:
	# 黄＋任意に、持ち越しの黄1個と当ターン抽選の黄1個。黄の枠と任意枠で同じ1個は使えない。
	var selection: PaymentSelection = _create(S.yellow_any_no_effect, [ManaColor.YELLOW], [ManaColor.YELLOW])["selection"]
	assert_eq(_texts(selection.choices_for(0)), _texts([yellow, carried_yellow]))
	assert_eq(_texts(selection.choices_for(1)), _texts([yellow, carried_yellow]))

	selection.select(0, carried_yellow)
	selection.select(1, yellow)
	assert_true(selection.is_complete())

	# 黄の枠を抽選分に変えると、任意枠の抽選分とは両立しないので任意枠の選択を外す。
	selection.select(0, yellow)

	assert_true(selection.selected_kind(0).equals(yellow))
	assert_null(selection.selected_kind(1))
	assert_false(selection.is_complete())


func test_a_kind_not_offered_for_the_slot_cannot_be_chosen() -> void:
	var selection: PaymentSelection = _create(S.yellow_any_no_effect, [ManaColor.YELLOW, ManaColor.RED])["selection"]

	assert_false(selection.select(1, blue))
	assert_false(selection.select(2, red))
	assert_push_error_count(2)


func test_it_cannot_be_created_without_payments() -> void:
	assert_null(PaymentSelection.create(S.red1_damage6.id, []))
	assert_push_error_count(1)
