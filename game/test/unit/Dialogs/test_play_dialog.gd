extends GutTest
## カード使用の画面（シーン。M4-UI-001）。1画面で、詳細・合法な支払い候補・使う前の必要選択（追加の支払い・対象など）を選ぶ。
## 支払いの候補・何を選ばせるかは core の答えのまま出し、選び終えるまで使用を押せず、キャンセルでは何も変えない。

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


## 画面を開き、印字コストの枠ごとに colors の色（持越でない実マナ）の種類を選ぶ（自動で選ばれている枠はそのまま）。
func _open(battle: Battle, card: CardInstance, colors: Array = []) -> PlayDialog:
	var dialog := PlayDialog.create(battle, card, _on_use, _on_cancel)
	add_child_autofree(dialog)
	for slot in colors.size():
		_pay(dialog, slot, colors[slot])
	return dialog


## slot 枠目の支払いの選択肢から、color の色（払う色も同じ）の種類のボタンを押す。
func _pay(dialog: PlayDialog, slot: int, color: int, paid_as: int = -1) -> void:
	var section: Node = _node(dialog, "PaymentSlots").get_child(slot)
	var choices: Array[ManaKind] = dialog._selection.choices_for(slot)
	var want_paid: int = color if paid_as < 0 else paid_as
	for i in choices.size():
		if choices[i].color == color and choices[i].paid_as == want_paid and not choices[i].is_carried:
			_buttons(section)[i].pressed.emit()
			return
	fail_test("%d枠目に払える種類がありません" % slot)


func _node(dialog: Node, node_name: String) -> Node:
	return dialog.find_child(node_name, true, false)


func _buttons(section: Node) -> Array:
	return section.find_child("Options", true, false).get_children()


func test_a_unique_payment_is_chosen_automatically_and_the_card_can_be_used_at_once() -> void:
	var slash := C.instance(1, CardCatalog.slash)
	var battle: Battle = C.versus([slash], [ManaColor.RED, ManaColor.BLUE])
	var dialog := _open(battle, slash)

	assert_eq((_node(dialog, "CardDetail").find_child("NameLabel", true, false) as Label).text, slash.name)
	assert_eq(_node(dialog, "PaymentSlots").get_child_count(), 1)
	assert_eq(_buttons(_node(dialog, "PaymentSlots").get_child(0)).size(), 1, "合法な実マナ（赤）だけが候補")
	assert_false(_node(dialog, "ExtraSection").visible)
	assert_eq(_node(dialog, "PromptSections").get_child_count(), 0)
	assert_false((_node(dialog, "ConfirmButton") as Button).disabled)

	(_node(dialog, "ConfirmButton") as Button).pressed.emit()
	(_node(dialog, "ConfirmButton") as Button).pressed.emit()

	assert_eq(_used.size(), 1, "使用の通知は1回だけ")
	assert_eq(_used[0].payment, S.ids(battle, [ManaColor.RED]))


func test_several_meaningful_payments_must_be_chosen_and_the_branch_art_highlights_the_paid_branch() -> void:
	var branch := C.instance(1, CardCatalog.branch_art)
	var battle: Battle = C.versus([branch], [ManaColor.YELLOW, ManaColor.RED, ManaColor.BLUE])
	var dialog := _open(battle, branch)
	var use := _node(dialog, "ConfirmButton") as Button
	var detail := _node(dialog, "CardDetail") as CardDetail

	# 黄の枠は1通りなので選んである。任意枠は赤・青から選ぶまで使えず、枝も強調しない。
	assert_eq(_buttons(_node(dialog, "PaymentSlots").get_child(0)).size(), 1)
	assert_eq(_buttons(_node(dialog, "PaymentSlots").get_child(1)).size(), 2)
	assert_true(use.disabled)
	assert_eq(detail.active_branch_index(), -1)

	_pay(dialog, 1, ManaColor.BLUE)
	assert_false(use.disabled)
	assert_eq(detail.active_branch_index(), 1, "青の枝")

	_pay(dialog, 1, ManaColor.RED)
	assert_eq(detail.active_branch_index(), 0, "選び直すと赤の枝")
	use.pressed.emit()

	assert_eq(_used.size(), 1)
	assert_true(battle.play(_used[0]).is_ok())


func test_white_mana_in_the_branch_slot_chooses_the_color_to_pay_as() -> void:
	var branch := C.instance(1, CardCatalog.branch_art)
	var battle: Battle = C.versus([branch], [ManaColor.YELLOW, ManaColor.WHITE])
	var dialog := _open(battle, branch)
	var use := _node(dialog, "ConfirmButton") as Button

	# 白は黄の枠にも任意枠にも払えるので、どちらの枠も選ぶまで使えない。
	# 任意枠の候補は、黄と、白を赤・青・黄のどれとして払うかの別の3つ。
	assert_eq(_buttons(_node(dialog, "PaymentSlots").get_child(0)).size(), 2)
	assert_eq(_buttons(_node(dialog, "PaymentSlots").get_child(1)).size(), 4)
	assert_true(use.disabled)
	_pay(dialog, 0, ManaColor.YELLOW)
	assert_true(use.disabled)
	_pay(dialog, 1, ManaColor.WHITE, ManaColor.YELLOW)
	assert_eq((_node(dialog, "CardDetail") as CardDetail).active_branch_index(), 2, "黄として払うので黄の枝")
	use.pressed.emit()

	assert_eq(_used[0].payment_colors[1], ManaColor.YELLOW)
	assert_true(battle.play(_used[0]).is_ok())


func test_tenjin_lists_the_unpaid_mana_and_toggles_the_extra_payment_into_the_request() -> void:
	var tenjin := C.instance(1, CardCatalog.tenjin)
	var battle: Battle = C.versus([tenjin], [ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW])
	var dialog := _open(battle, tenjin, [ManaColor.RED, ManaColor.RED])
	var section: Node = _node(dialog, "ExtraSection")

	# 印字コストに使う赤2個を除いた、青と黄が選択肢。初期は未選択で、何も選ばなくても使える（追加0個）。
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


func test_deprive_with_an_empty_pool_asks_for_nothing_more() -> void:
	var deprive := C.instance(1, CardCatalog.deprive)
	var battle: Battle = C.versus([deprive], [ManaColor.YELLOW, ManaColor.BLUE])
	var dialog := _open(battle, deprive)

	assert_eq(_node(dialog, "PromptSections").get_child_count(), 0)
	assert_false((_node(dialog, "ConfirmButton") as Button).disabled)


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


func test_tune_asks_for_the_mana_then_the_new_color_before_it_can_be_used() -> void:
	var tune := C.instance(1, CardCatalog.tune)
	var battle: Battle = C.versus([tune], [ManaColor.YELLOW, ManaColor.RED, ManaColor.BLUE], {"bag_contents": [ManaColor.BLUE, ManaColor.RED] as Array[int]})
	var dialog := _open(battle, tune, [ManaColor.YELLOW])
	var use := _node(dialog, "ConfirmButton") as Button
	var sections: Array = _node(dialog, "PromptSections").get_children()

	# 支払いに使わない赤・青がマナの選択肢。色の選択肢は、マナを選ぶまで隠れている。
	assert_eq(sections.size(), 2)
	assert_eq(_buttons(sections[0]).size(), 2)
	assert_false(sections[1].visible)
	assert_true(use.disabled)

	_buttons(sections[0])[0].pressed.emit()
	assert_true(sections[1].visible)
	# 赤を選んだので、変えられる色は青・黄。
	assert_eq(_buttons(sections[1]).size(), 2)
	assert_true(use.disabled)

	_buttons(sections[1])[1].pressed.emit()
	assert_false(use.disabled)
	use.pressed.emit()

	assert_eq(_used.size(), 1)
	assert_eq(_used[0].choice, {"mana": S.ids(battle, [ManaColor.RED])[0], "color": ManaColor.YELLOW})
	assert_true(battle.play(_used[0]).is_ok())
	assert_eq(battle.hero.available_mana[0].color, ManaColor.YELLOW)


func test_changing_the_chosen_mana_drops_a_color_that_is_no_longer_valid() -> void:
	var tune := C.instance(1, CardCatalog.tune)
	var battle: Battle = C.versus([tune], [ManaColor.YELLOW, ManaColor.RED, ManaColor.BLUE], {"bag_contents": [ManaColor.BLUE] as Array[int]})
	var dialog := _open(battle, tune, [ManaColor.YELLOW])
	var use := _node(dialog, "ConfirmButton") as Button
	var sections: Array = _node(dialog, "PromptSections").get_children()

	_buttons(sections[0])[0].pressed.emit()
	_buttons(sections[1])[0].pressed.emit()
	assert_false(use.disabled)

	# 赤から青に選び直すと、選んでいた色（青）は変えられなくなり、選び直しになる。
	_buttons(sections[0])[1].pressed.emit()
	assert_true(use.disabled)
	assert_eq(_buttons(sections[1]).size(), 2)


func test_the_upgraded_tune_also_asks_for_the_color_to_draw() -> void:
	var tune := C.instance(1, CardCatalog.tune, true)
	var contents: Array[int] = [ManaColor.RED, BagToken.whitened(ManaColor.BLUE)]
	var battle: Battle = C.versus([tune], [ManaColor.YELLOW, ManaColor.RED], {"bag_contents": contents})
	var dialog := _open(battle, tune, [ManaColor.YELLOW])
	var use := _node(dialog, "ConfirmButton") as Button
	var sections: Array = _node(dialog, "PromptSections").get_children()

	assert_eq(sections.size(), 3)
	# マナは赤1個だけなので自動で選ばれ、色（青・黄）とドローする色（赤・白）を選ぶ。
	assert_true(use.disabled)
	_buttons(sections[1])[0].pressed.emit()
	assert_true(use.disabled)
	assert_eq(_buttons(sections[2]).size(), 2)
	_buttons(sections[2])[1].pressed.emit()
	assert_false(use.disabled)
	use.pressed.emit()

	assert_eq(_used[0].choice["draw"], ManaColor.WHITE)
	assert_true(battle.play(_used[0]).is_ok())
	assert_eq(battle.hero.available_mana[1].color, ManaColor.WHITE)


func test_reorganize_shows_the_offered_individuals_and_applies_the_chosen_color() -> void:
	var card := C.instance(1, CardCatalog.reorganize)
	var contents: Array[int] = [BagToken.bombed(ManaColor.RED, false), ManaColor.BLUE]
	var battle: Battle = C.hero_turn([card], [ManaColor.YELLOW], [], S.HP, DeterministicRandom.from_seed(3), {"bag_contents": contents})
	var dialog := _open(battle, card, [ManaColor.YELLOW])
	var use := _node(dialog, "ConfirmButton") as Button
	var sections: Array = _node(dialog, "PromptSections").get_children()

	# 袋は2個なので、候補は両方。選ぶまで使えない。
	assert_eq(_buttons(sections[0]).size(), 2)
	assert_true(use.disabled)

	# 爆弾の個体（位置0）を選ぶと、赤・青・黄のどれにも変えられる。
	var bomb_button: Node = _buttons(sections[0]).filter(func(b: Node) -> bool: return b.tooltip_text == GameText.color(BagToken.BOMB))[0]
	bomb_button.pressed.emit()
	assert_eq(_buttons(sections[1]).size(), 3)
	_buttons(sections[1])[2].pressed.emit()
	use.pressed.emit()

	assert_eq(_used[0].choice, {"mana": 0, "color": ManaColor.YELLOW})
	assert_true(battle.play(_used[0]).is_ok())
	assert_eq(battle.hero.bag.tokens(), [ManaColor.YELLOW, ManaColor.BLUE] as Array[int])
