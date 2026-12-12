extends GutTest
## 分岐術（黄＋任意。任意枠赤：8→11ダメージ、青：7→10バリア、黄：4→6ダメージ＋3→4バリア＋即時追加抽選1）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


# 期待値はSPECの表から独立に書く。[任意枠の色, 強化済みか, ダメージ, バリア, 追加抽選]
var _branches: Array = [
	[ManaColor.RED, false, 8, 0, 0],
	[ManaColor.RED, true, 11, 0, 0],
	[ManaColor.BLUE, false, 0, 7, 0],
	[ManaColor.BLUE, true, 0, 10, 0],
	[ManaColor.YELLOW, false, 4, 3, 1],
	[ManaColor.YELLOW, true, 6, 4, 1],
]


func test_it_branches_by_the_color_actually_paid_in_the_any_slot() -> void:
	for branch in _branches:
		var card := C.instance(1, CardCatalog.branch_art, branch[1])
		var battle: Battle = C.hero_turn([card], [ManaColor.YELLOW, branch[0]])

		C.play(battle, card, [ManaColor.YELLOW, branch[0]])

		assert_eq(battle.enemy.hp, S.HP - branch[2], str(branch))
		assert_eq(battle.hero.barrier, branch[3], str(branch))
		assert_eq(battle.hero.available_mana.size(), branch[4], str(branch))


func test_the_extra_draw_of_yellow_is_treated_like_the_turn_draw_and_can_be_used_and_saved() -> void:
	var card := C.instance(1, CardCatalog.branch_art)
	var random := S.ScriptedRandom.new()
	var battle: Battle = C.hero_turn([card], [ManaColor.YELLOW, ManaColor.YELLOW], [], S.HP, random)

	C.play(battle, card, [ManaColor.YELLOW, ManaColor.YELLOW])

	assert_eq(random.calls, 1)
	assert_eq(battle.hero.available_mana.size(), 1)
	var drawn: Mana = battle.hero.available_mana[0]
	assert_false(drawn.is_carried)
	battle.end_turn([drawn.id] as Array[int])
	assert_eq(S.ids_of(battle.hero.pool), [drawn.id])


func test_it_cannot_be_used_unless_the_first_slot_is_yellow() -> void:
	for colors in [[ManaColor.RED, ManaColor.RED], [ManaColor.BLUE, ManaColor.YELLOW]]:
		var card := C.instance(1, CardCatalog.branch_art)
		var battle: Battle = C.hero_turn([card], colors)

		assert_false(C.can_play(battle, card, colors), str(colors))


func test_it_does_not_attach_a_pending_effect() -> void:
	assert_false(CardCatalog.branch_art.effect.declares_pending_effect())
	assert_true(CardCatalog.branch_art.effect.has_immediate_effect())


func test_a_branch_with_a_negative_value_is_refused() -> void:
	assert_null(BranchOutcome.create(Upgradable.new(-1, 0)))
	assert_null(BranchOutcome.create(null, Upgradable.new(0, -1)))
	assert_null(BranchOutcome.create(null, null, -1))
	assert_push_error_count(3)


func test_all_three_branches_are_required() -> void:
	assert_null(BranchArtEffect.create(null, BranchOutcome.create(), BranchOutcome.create()))
	assert_push_error_count(1)


func test_a_payment_without_the_branch_slot_is_illegal() -> void:
	var effect := BranchArtEffect.create(BranchOutcome.create(), BranchOutcome.create(), BranchOutcome.create())
	var card := C.instance(1, CardCatalog.branch_art)
	var battle: Battle = C.hero_turn([card], [ManaColor.YELLOW, ManaColor.RED])
	var usage := Usage.new(battle, Side.HERO, card, [battle.hero.available_mana[0]] as Array[Mana], null)

	assert_ne(effect.find_error(usage), "")
