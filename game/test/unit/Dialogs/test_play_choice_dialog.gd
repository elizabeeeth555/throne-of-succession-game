extends GutTest
## 使う前の必要選択の画面（シーン）。何を選ばせるかは core の答えのまま出し、選び終えるまで使用を押せず、キャンセルでは何も変えない。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

var _used: Array[PlayRequest] = []
var _cancelled: int = 0


func before_each() -> void:
	_used.clear()
	_cancelled = 0


func _on_use(request: PlayRequest) -> void:
	_used.append(request)


func _on_cancel() -> void:
	_cancelled += 1


func _open(battle: Battle, card: CardInstance, colors: Array) -> PlayChoiceDialog:
	var base := PlayRequest.new(card.key, S.ids(battle, colors))
	var dialog := PlayChoiceDialog.create(battle, card, base, _on_use, _on_cancel)
	add_child_autofree(dialog)
	return dialog


func _node(dialog: Node, node_name: String) -> Node:
	return dialog.find_child(node_name, true, false)


func _buttons(section: Node) -> Array:
	return section.find_child("Options", true, false).get_children()


func test_a_card_without_extra_payment_or_choice_does_not_need_the_dialog() -> void:
	var slash := C.instance(1, CardCatalog.slash)
	var battle: Battle = C.versus([slash], [ManaColor.RED])

	assert_false(PlayChoiceDialog.is_needed(battle, slash, PlayRequest.new(slash.key, S.ids(battle, [ManaColor.RED]))))


func test_tenjin_lists_the_unpaid_mana_and_toggles_the_extra_payment_into_the_request() -> void:
	var tenjin := C.instance(1, CardCatalog.tenjin)
	var battle: Battle = C.versus([tenjin], [ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW])
	assert_true(PlayChoiceDialog.is_needed(battle, tenjin, PlayRequest.new(tenjin.key, S.ids(battle, [ManaColor.RED, ManaColor.RED]))))
	var dialog := _open(battle, tenjin, [ManaColor.RED, ManaColor.RED])
	var section: Node = _node(dialog, "ExtraSection")

	# 印字コストに使う赤2個を除いた、青と黄が選択肢。何も選ばなくても使える（追加0個）。
	assert_true(section.visible)
	assert_eq(_buttons(section).size(), 2)
	assert_false((_node(dialog, "ConfirmButton") as Button).disabled)

	_buttons(section)[0].pressed.emit()
	_buttons(section)[1].pressed.emit()
	_buttons(section)[0].pressed.emit()
	(_node(dialog, "ConfirmButton") as Button).pressed.emit()

	assert_eq(_used.size(), 1)
	assert_eq(_used[0].extra_payment, [S.ids(battle, [ManaColor.YELLOW])[0]] as Array[int])
	assert_true(battle.can_play(_used[0]))


func test_deprive_requires_choosing_an_enemy_pool_mana_before_it_can_be_used() -> void:
	var deprive := C.instance(1, CardCatalog.deprive)
	var battle: Battle = C.versus([deprive], [ManaColor.YELLOW, ManaColor.BLUE], {}, {"pool": [ManaColor.RED, ManaColor.BLUE]})
	var dialog := _open(battle, deprive, [ManaColor.YELLOW, ManaColor.BLUE])
	var use := _node(dialog, "ConfirmButton") as Button
	var sections: Array = _node(dialog, "PromptSections").get_children()

	assert_false(_node(dialog, "ExtraSection").visible)
	assert_eq(sections.size(), 1)
	assert_eq(_buttons(sections[0]).size(), 2)
	assert_eq((sections[0].find_child("TitleLabel", true, false) as Label).text, GameText.choice_prompt(ChoicePromptKind.DESTROY_ENEMY_POOL_MANA))
	assert_true(use.disabled)

	var target: Mana = battle.enemy.pool[1]
	_buttons(sections[0])[1].pressed.emit()
	assert_false(use.disabled)
	use.pressed.emit()

	assert_eq(_used.size(), 1)
	assert_eq(_used[0].choice, target.id)
	assert_true(battle.play(_used[0]).is_ok())
	assert_eq(battle.enemy.pool.size(), 1)


func test_deprive_with_an_empty_pool_needs_no_dialog() -> void:
	var deprive := C.instance(1, CardCatalog.deprive)
	var battle: Battle = C.versus([deprive], [ManaColor.YELLOW, ManaColor.BLUE])

	assert_false(PlayChoiceDialog.is_needed(battle, deprive, PlayRequest.new(deprive.key, S.ids(battle, [ManaColor.YELLOW, ManaColor.BLUE]))))


func test_the_ignite_return_target_follows_the_extra_payment_of_tenjin() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var tenjin := C.instance(2, CardCatalog.tenjin)
	var battle: Battle = C.versus([ignite, tenjin], [ManaColor.YELLOW, ManaColor.RED, ManaColor.RED, ManaColor.RED, ManaColor.BLUE])
	C.play(battle, ignite, [ManaColor.YELLOW])
	var dialog := _open(battle, tenjin, [ManaColor.RED, ManaColor.RED])
	var use := _node(dialog, "ConfirmButton") as Button
	var extra: Node = _node(dialog, "ExtraSection")
	var prompts: Node = _node(dialog, "PromptSections")

	# 払う赤2個から返却を選ぶ。選択肢が2個あるので選ぶまで使えない。
	assert_eq(_buttons(prompts.get_child(0)).size(), 2)
	assert_true(use.disabled)

	# 追加に赤を足すと、返却の選択肢に増える。
	_buttons(extra)[0].pressed.emit()
	assert_eq(_buttons(prompts.get_child(0)).size(), 3)
	_buttons(prompts.get_child(0))[2].pressed.emit()
	assert_false(use.disabled)
	use.pressed.emit()

	assert_eq(_used.size(), 1)
	assert_true(battle.play(_used[0]).is_ok())
	assert_eq(battle.hero.available_mana.size(), 2, "返却した赤と、使わなかった青")


func test_a_single_option_is_chosen_automatically() -> void:
	var ignite := C.instance(1, CardCatalog.ignite)
	var slash := C.instance(2, CardCatalog.slash)
	var battle: Battle = C.versus([ignite, slash], [ManaColor.YELLOW, ManaColor.RED])
	C.play(battle, ignite, [ManaColor.YELLOW])
	var dialog := _open(battle, slash, [ManaColor.RED])
	var use := _node(dialog, "ConfirmButton") as Button

	assert_false(use.disabled)
	use.pressed.emit()

	assert_true(battle.can_play(_used[0]))


func test_cancel_notifies_once_and_changes_nothing() -> void:
	var deprive := C.instance(1, CardCatalog.deprive)
	var battle: Battle = C.versus([deprive], [ManaColor.YELLOW, ManaColor.BLUE], {}, {"pool": [ManaColor.RED]})
	var before: String = S.snapshot(battle)
	var dialog := _open(battle, deprive, [ManaColor.YELLOW, ManaColor.BLUE])

	(_node(dialog, "CancelButton") as Button).pressed.emit()
	(_node(dialog, "CancelButton") as Button).pressed.emit()

	assert_eq(_cancelled, 1)
	assert_eq(_used.size(), 0)
	assert_eq(S.snapshot(battle), before)
