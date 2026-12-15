extends GutTest
## 三原色（レア。技・攻撃、黄1）：この自ターンに赤・青・黄をすべて払った後だけ使え、敵に15ダメージ（特殊強化は20）を与えて、
## 自分の現在の袋の通常色1個を一様ランダムに白へ置換する。通常版の白は補充で解除、三原色＋は当該戦闘内の補充にも維持。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

const R: int = ManaColor.RED
const B: int = ManaColor.BLUE
const Y: int = ManaColor.YELLOW
const W: int = ManaColor.WHITE


# 赤・青・黄を1回ずつ払った自ターンの途中（斬撃・結界・結界展延を使い、黄1個が残る）。
func _after_three_colors(card: CardInstance, contents: Array[int], composition: Array[int] = [], random: RandomSource = null) -> Battle:
	var slash := C.instance(21, CardCatalog.slash)
	var ward := C.instance(22, CardCatalog.ward)
	var support := C.instance(23, CardCatalog.barrier_extend)
	var overrides: Dictionary = {"bag_contents": contents}
	if not composition.is_empty():
		overrides["bag_composition"] = composition
	var battle: Battle = C.versus([card, slash, ward, support], [R, B, Y, Y], overrides)
	if random != null:
		battle = battle.fork(random)
	C.play(battle, slash, [R])
	C.play(battle, ward, [B])
	C.play(battle, support, [Y])
	return battle


func _play(battle: Battle, card: CardInstance) -> PlayOutcome:
	return C.play(battle, card, [Y])


func test_the_card_is_the_spec_attack_card_costing_one_yellow() -> void:
	assert_eq(CardCatalog.three_colors.name, "三原色")
	assert_eq(CardCatalog.three_colors.kind, CardKind.ATTACK)
	assert_eq(CardCatalog.three_colors.style, CardStyle.TECHNIQUE)
	assert_eq(CardCatalog.three_colors.cost, [CostSlot.YELLOW] as Array[int])


func test_it_cannot_be_used_until_red_blue_and_yellow_have_all_been_paid_this_turn() -> void:
	var card := C.instance(1, CardCatalog.three_colors)
	var slash := C.instance(2, CardCatalog.slash)
	var ward := C.instance(3, CardCatalog.ward)
	var battle: Battle = C.versus([card, slash, ward], [R, B, Y, Y])

	assert_false(battle.can_play(PlayRequest.new(card.key, S.ids(battle, [Y]))))
	C.play(battle, slash, [R])
	C.play(battle, ward, [B])
	# 赤・青を払っただけでは足りない。三原色自身の黄の支払いは数えない。
	assert_false(battle.can_play(PlayRequest.new(card.key, S.ids(battle, [Y]))))


func test_it_can_be_used_once_all_three_colors_were_paid_and_deals_15() -> void:
	var card := C.instance(1, CardCatalog.three_colors)
	var battle: Battle = _after_three_colors(card, [R, B, Y] as Array[int])
	var hp: int = battle.enemy.hp

	assert_true(_play(battle, card).is_ok())

	assert_eq(battle.enemy.hp, hp - 15)


func test_the_upgraded_card_deals_20() -> void:
	var card := C.instance(1, CardCatalog.three_colors, true)
	var battle: Battle = _after_three_colors(card, [R, B, Y] as Array[int])
	var hp: int = battle.enemy.hp

	_play(battle, card)

	assert_eq(battle.enemy.hp, hp - 20)


func test_a_white_paid_as_a_color_counts_as_that_color_for_the_condition() -> void:
	var card := C.instance(1, CardCatalog.three_colors)
	var slash := C.instance(2, CardCatalog.slash)
	var ward := C.instance(3, CardCatalog.ward)
	var support := C.instance(4, CardCatalog.barrier_extend)
	var battle: Battle = C.versus([card, slash, ward, support], [W, W, W, Y])
	for pair in [[slash, [R] as Array[int]], [ward, [B] as Array[int]], [support, [Y] as Array[int]]]:
		var request := PlayRequest.new(pair[0].key, S.ids(battle, [W]), null, [] as Array[int], {}, pair[1])
		assert_true(battle.play(request).is_ok())

	assert_true(battle.can_play(PlayRequest.new(card.key, S.ids(battle, [Y]))))


func test_one_normal_color_in_the_current_bag_becomes_white_and_the_bag_keeps_its_size_and_positions() -> void:
	var card := C.instance(1, CardCatalog.three_colors)
	var battle: Battle = _after_three_colors(card, [R, B, Y, R] as Array[int])

	_play(battle, card)

	# 乱数が常に0を返すので、通常色の先頭が白になる。個数は増えず、残りの位置も変わらない。
	var tokens: Array[int] = battle.hero.bag.tokens()
	assert_eq(tokens.size(), 4)
	assert_true(BagToken.is_white(tokens[0]))
	assert_eq(tokens.slice(1), [B, Y, R] as Array[int])
	assert_eq(battle.hero.bag.refill_composition, S.STANDARD_BAG)
	assert_eq(battle.mana_events.map(func(e: ManaEvent) -> int: return e.kind), [ManaEvent.Kind.WHITENED])


func test_the_individual_is_chosen_uniformly_among_the_normal_colors_only() -> void:
	var card := C.instance(1, CardCatalog.three_colors)
	var random := S.ScriptedRandom.new([1])
	var contents: Array[int] = [BagToken.bombed(R, false), R, BagToken.whitened(B), B, Y]
	var battle: Battle = _after_three_colors(card, contents, [], random)

	_play(battle, card)

	# 通常色は位置1・3・4の3個。そのうち2番目（位置3）が白になる。
	assert_eq(random.last_max_value, 3)
	assert_true(BagToken.is_white(battle.hero.bag.tokens()[3]))
	assert_eq(BagToken.origin_color(battle.hero.bag.tokens()[3]), B)


func test_with_only_white_and_bomb_left_the_whitening_is_skipped_but_the_damage_applies() -> void:
	var card := C.instance(1, CardCatalog.three_colors)
	var contents: Array[int] = [BagToken.whitened(R), BagToken.bombed(B, false)]
	var battle: Battle = _after_three_colors(card, contents)
	var hp: int = battle.enemy.hp

	assert_true(_play(battle, card).is_ok())

	assert_eq(battle.enemy.hp, hp - 15)
	assert_eq(battle.hero.bag.tokens(), contents)
	assert_eq(battle.mana_events.size(), 0)


func test_an_empty_bag_is_refilled_before_the_whitening() -> void:
	var card := C.instance(1, CardCatalog.three_colors)
	var battle: Battle = _after_three_colors(card, [] as Array[int], [R, B] as Array[int])

	_play(battle, card)

	var tokens: Array[int] = battle.hero.bag.tokens()
	assert_eq(tokens.size(), 2)
	assert_true(BagToken.is_white(tokens[0]))
	assert_eq(tokens[1], B)


func test_the_normal_version_loses_the_white_at_the_next_refill_but_the_upgraded_one_keeps_it() -> void:
	for upgraded in [false, true]:
		var card := C.instance(1, CardCatalog.three_colors, upgraded)
		var composition: Array[int] = [R, B]
		var battle: Battle = _after_three_colors(card, [R, B] as Array[int], composition)
		_play(battle, card)
		assert_true(BagToken.is_white(battle.hero.bag.tokens()[0]))

		# 袋を引き切って詰め直す（自ターンを2回回すと、白のいる袋を引き切って補充する）。
		S.pass_round(battle)
		S.pass_round(battle)

		var refilled_whites: int = battle.hero.bag.count_of(W)
		for mana in battle.hero.available_mana:
			if mana.color == W:
				refilled_whites += 1
		assert_eq(battle.hero.bag.refill_composition.filter(func(t: int) -> bool: return BagToken.is_white(t)).size(), 1 if upgraded else 0, "強化=%s" % upgraded)
		assert_true(refilled_whites >= (1 if upgraded else 0))


func test_the_upgraded_card_also_whitens_the_corresponding_reserve_individual() -> void:
	var bag := ManaBag.create_ordered([R, B, Y] as Array[int], 3, [R] as Array[int], [R, B, Y] as Array[int])
	var combatant_setup := CombatantSetup.new(S.HP, S.hand(), [R, B, Y] as Array[int], 3, 2, [] as Array[CombatantTrait], true)
	var combatant: Combatant = Combatant.create(combatant_setup, null)
	combatant.bag = bag
	var battle: Battle = Battle.from_state(combatant, Combatant.create(S.setup(), null), Side.HERO, S.ScriptedRandom.new())

	assert_true(battle.whiten_random(Side.HERO, true))

	assert_true(BagToken.is_white(bag.tokens()[0]))
	assert_true(BagToken.is_white(bag.reserve_tokens()[0]))
	assert_true(BagToken.is_white(bag.refill_composition[0]))
	assert_eq(bag.reserve_tokens().slice(1), [B, Y] as Array[int])


func test_a_white_made_by_the_card_can_be_drawn_and_paid_as_any_color() -> void:
	var card := C.instance(1, CardCatalog.three_colors)
	var battle: Battle = _after_three_colors(card, [R, B, Y] as Array[int])
	_play(battle, card)
	S.pass_round(battle)

	var whites: Array = battle.hero.available_mana.filter(func(m: Mana) -> bool: return m.color == W)
	assert_eq(whites.size(), 1)
