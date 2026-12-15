extends GutTest
## 実装済みの28種（通常22種・レア6種。数値だけの7種と、効果のある21種）の定義と、戦闘での本体解決まで。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

# SPECの表をそのまま写した期待値。コード側の定義とは独立に書く。
# [id, 名前, 種類, 流派, コスト, ダメージ, 強化後ダメージ, バリア, 強化後バリア]
var _spec_table: Array = [
	["basic_attack", "基本攻撃", CardKind.ATTACK, CardStyle.COMMON, [CostSlot.RED], 4, 6, 0, 0],
	["basic_defense", "基本防御", CardKind.DEFENSE, CardStyle.COMMON, [CostSlot.BLUE], 0, 0, 3, 5],
	["slash", "斬撃", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED], 5, 7, 0, 0],
	["heavy_blow", "重撃", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED, CostSlot.RED], 11, 14, 0, 0],
	["ward", "結界", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.BLUE], 0, 0, 4, 6],
	["power_strike", "強撃", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED, CostSlot.ANY], 9, 12, 0, 0],
	["king_cleave", "王断", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED, CostSlot.RED, CostSlot.RED], 18, 22, 0, 0],
]

# 数値だけではないカード。効果の値は各カードのテストで確かめる。
# 増幅は初代王のデッキの通常版で、流派は増幅の分類（技）。
var _effect_card_table: Array = [
	["basic_support", "基本補助", CardKind.SUPPORT, CardStyle.COMMON, [CostSlot.YELLOW]],
	["parry", "受け流し", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.BLUE]],
	["branch_art", "分岐術", CardKind.SUPPORT, CardStyle.TECHNIQUE, [CostSlot.YELLOW, CostSlot.ANY]],
	["amplify", "増幅", CardKind.SUPPORT, CardStyle.TECHNIQUE, [CostSlot.YELLOW, CostSlot.ANY]],
	# M4-CARD-001 の通常10種（効果の値は各カードのテストで確かめる。王断は数値だけなので上の表）と、M4-CARD-002 のレア4種。
	["chain_blade", "連刃", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED]],
	["finisher", "終撃", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED, CostSlot.RED]],
	["ignite", "点火", CardKind.SUPPORT, CardStyle.POWER, [CostSlot.YELLOW]],
	["intercept", "迎撃", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.BLUE, CostSlot.ANY]],
	["barrier_release", "護壁解放", CardKind.ATTACK, CardStyle.GUARD, [CostSlot.RED, CostSlot.ANY]],
	["barrier_extend", "結界展延", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.YELLOW]],
	["shield_bash", "盾打", CardKind.ATTACK, CardStyle.GUARD, [CostSlot.RED]],
	["zanshin", "残心", CardKind.SUPPORT, CardStyle.GUARD, [CostSlot.BLUE]],
	["deprive", "剥奪", CardKind.ATTACK, CardStyle.TECHNIQUE, [CostSlot.YELLOW, CostSlot.BLUE]],
	["tenjin", "天尽", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED, CostSlot.RED]],
	["warfire", "戦火", CardKind.SUPPORT, CardStyle.POWER, [CostSlot.YELLOW]],
	["mirror_realm", "鏡界", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.BLUE, CostSlot.BLUE]],
	["guardian_oath", "守護の誓い", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.BLUE]],
	# M4-CARD-001 の爆撃・再編（通常22種がそろう）と、M4-CARD-002 の調律・三原色（レア6種がそろう）。
	["bombard", "爆撃", CardKind.SUPPORT, CardStyle.TECHNIQUE, [CostSlot.YELLOW, CostSlot.RED]],
	["reorganize", "再編", CardKind.SUPPORT, CardStyle.TECHNIQUE, [CostSlot.YELLOW]],
	["tune", "調律", CardKind.SUPPORT, CardStyle.TECHNIQUE, [CostSlot.YELLOW]],
	["three_colors", "三原色", CardKind.ATTACK, CardStyle.TECHNIQUE, [CostSlot.YELLOW]],
]


func test_effect_cards_have_the_spec_id_name_kind_style_and_cost() -> void:
	for row in _effect_card_table:
		var definition: CardDefinition = CardCatalog.get_definition(row[0])
		assert_eq(definition.id, row[0])
		assert_eq(definition.name, row[1], row[0])
		assert_eq(definition.kind, row[2], row[0])
		assert_eq(definition.style, row[3], row[0])
		assert_eq(definition.cost, row[4], row[0])


func test_numeric_cards_have_the_spec_values() -> void:
	for row in _spec_table:
		var definition: CardDefinition = CardCatalog.get_definition(row[0])
		assert_eq(definition.id, row[0])
		assert_eq(definition.name, row[1], row[0])
		assert_eq(definition.kind, row[2], row[0])
		assert_eq(definition.style, row[3], row[0])
		assert_eq(definition.cost, row[4], row[0])
		# 数値だけのカードなので、共通効果に数値を持たせる。
		assert_true(definition.effect is FixedEffect, row[0])
		var effect := definition.effect as FixedEffect
		assert_eq([effect.damage.normal, effect.damage.upgraded], [row[5], row[6]], row[0])
		assert_eq([effect.barrier.normal, effect.barrier.upgraded], [row[7], row[8]], row[0])


func test_normal_and_upgraded_instances_differ_only_in_resolved_values_and_the_upgrade_mark() -> void:
	for row in _spec_table:
		var definition: CardDefinition = CardCatalog.get_definition(row[0])
		var normal := CardInstance.new(1, definition, false)
		var upgraded := CardInstance.new(2, definition, true)

		assert_eq(normal.name, row[1])
		assert_eq(upgraded.name, row[1] + "＋")
		for card in [normal, upgraded]:
			assert_same(card.definition, definition)
			assert_eq(card.kind, row[2])
			assert_eq(card.style, row[3])
			assert_eq(card.cost, row[4])

		# 個体は数値を持たないので、途中の状態の戦闘で実際に使い、相手のHPと自分のバリアの増減で確かめる。
		assert_eq(_resolve(normal), [row[5], row[7]], row[0])
		assert_eq(_resolve(upgraded), [row[6], row[8]], row[0])


## コストどおりのマナを持たせた英雄の自ターンからこの個体を使い、[相手が受けたダメージ, 自分が得たバリア] を返す。
func _resolve(card: CardInstance) -> Array:
	var available: Array = card.cost.map(func(slot: int) -> int:
		match slot:
			CostSlot.BLUE:
				return ManaColor.BLUE
			CostSlot.YELLOW:
				return ManaColor.YELLOW
		return ManaColor.RED)
	var hand: Array = [card]
	for i in range(10, 10 + S.HAND_SIZE - 1):
		hand.append(C.instance(i, CardCatalog.slash))
	var builder := Builder.new()
	builder.hero = Builder.CombatantState.new({"hand": hand, "available": available})
	builder.enemy = Builder.CombatantState.new({"hp": 100})
	var battle: Battle = builder.build()

	var payment: Array[int] = []
	payment.assign(S.ids_of(battle.hero.available_mana))
	battle.play(PlayRequest.new(card.id, payment))

	return [100 - battle.enemy.hp, battle.hero.barrier]


func test_catalog_has_only_the_target_cards_and_ids_are_unique() -> void:
	var expected: Array = []
	for row in _spec_table + _effect_card_table:
		expected.append(row[0])
	expected.sort()
	var actual: Array = CardCatalog.all().map(func(d: CardDefinition) -> String: return d.id)
	actual.sort()

	assert_eq(actual, expected)


func test_named_definitions_and_definitions_looked_up_by_id_are_the_same() -> void:
	assert_same(CardCatalog.heavy_blow, CardCatalog.get_definition("heavy_blow"))
	for definition in CardCatalog.all():
		assert_same(definition, CardCatalog.get_definition(definition.id))
		assert_true(CardCatalog.contains(definition.id))


func test_unknown_id_is_not_contained_and_lookup_reports_an_error() -> void:
	assert_false(CardCatalog.contains("unknown_card"))
	assert_null(CardCatalog.get_definition("unknown_card"))
	assert_push_error_count(1)


func test_exposed_collections_cannot_be_modified() -> void:
	assert_true(CardCatalog.all().is_read_only())
	assert_true(CardCatalog.power_strike.cost.is_read_only())


# ---- 戦闘での解決（支払い確定 → カード本体 → 勝敗判定） ----

const BASIC_ATTACK_ID: int = 1
const HEAVY_BLOW_PLUS_ID: int = 2
const WARD_ID: int = 3
const POWER_STRIKE_ID: int = 4
const BASIC_DEFENSE_ID: int = 5


func _battle_hand() -> Array[Playable]:
	return [
		CardInstance.new(BASIC_ATTACK_ID, CardCatalog.basic_attack, false),
		CardInstance.new(HEAVY_BLOW_PLUS_ID, CardCatalog.heavy_blow, true),
		CardInstance.new(WARD_ID, CardCatalog.ward, false),
		CardInstance.new(POWER_STRIKE_ID, CardCatalog.power_strike, false),
		CardInstance.new(BASIC_DEFENSE_ID, CardCatalog.basic_defense, false),
	]


## 常に0を返す乱数なので、袋は構成の先頭から順に引かれる。
func _create(hero_bag: Array[int], enemy_bag: Array[int], enemy_hp: int = 40) -> Battle:
	return Battle.start(
		CombatantSetup.new(40, _battle_hand(), hero_bag, S.DRAW_COUNT, S.MAX_POOL_SIZE),
		CombatantSetup.new(enemy_hp, _battle_hand(), enemy_bag, S.DRAW_COUNT, S.MAX_POOL_SIZE),
		S.ScriptedRandom.new())


func _mana_id(battle: Battle, index: int) -> int:
	return battle.active.available_mana[index].id


func test_a_direct_damage_of_an_attack_card_reduces_the_enemy_hp() -> void:
	var battle := _create([ManaColor.RED, ManaColor.RED, ManaColor.RED], [ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE])

	battle.play(PlayRequest.new(BASIC_ATTACK_ID, [_mana_id(battle, 0)]))
	assert_eq(battle.enemy.hp, 36)

	# 強化後の個体は強化後の値で解決する。
	battle.play(PlayRequest.new(HEAVY_BLOW_PLUS_ID, [_mana_id(battle, 0), _mana_id(battle, 1)]))
	assert_eq(battle.enemy.hp, 22)


func test_the_barrier_of_a_defense_card_absorbs_direct_damage_first() -> void:
	var battle := _create([ManaColor.RED, ManaColor.RED, ManaColor.BLUE], [ManaColor.BLUE, ManaColor.BLUE, ManaColor.RED])
	battle.end_turn([])

	# 敵：結界4＋基本防御3でバリア7。
	battle.play(PlayRequest.new(WARD_ID, [_mana_id(battle, 0)]))
	battle.play(PlayRequest.new(BASIC_DEFENSE_ID, [_mana_id(battle, 0)]))
	assert_eq(battle.enemy.barrier, 7)
	battle.end_turn([])

	# 英雄：基本攻撃4はすべて吸収、強撃9は残りバリア3で吸収し6がHPへ。
	battle.play(PlayRequest.new(BASIC_ATTACK_ID, [_mana_id(battle, 0)]))
	assert_eq([battle.enemy.hp, battle.enemy.barrier], [40, 3])
	battle.play(PlayRequest.new(POWER_STRIKE_ID, [_mana_id(battle, 0), _mana_id(battle, 1)]))
	assert_eq([battle.enemy.hp, battle.enemy.barrier], [34, 0])


func test_power_strike_is_paid_with_red_and_any_color_of_different_individuals() -> void:
	for any_color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		var battle := _create([ManaColor.RED, any_color, ManaColor.YELLOW], [ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE])
		var red: int = _mana_id(battle, 0)
		var other: int = _mana_id(battle, 1)

		assert_false(battle.can_play(PlayRequest.new(POWER_STRIKE_ID, [red])))
		assert_false(battle.can_play(PlayRequest.new(POWER_STRIKE_ID, [red, red])))

		battle.play(PlayRequest.new(POWER_STRIKE_ID, [red, other]))

		assert_eq(battle.enemy.hp, 31)


func test_the_red_slot_of_power_strike_cannot_be_filled_by_other_colors() -> void:
	var battle := _create([ManaColor.BLUE, ManaColor.YELLOW, ManaColor.BLUE], [ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE])

	assert_false(battle.can_play(PlayRequest.new(POWER_STRIKE_ID, [_mana_id(battle, 0), _mana_id(battle, 1)])))


func test_when_the_body_damage_brings_the_enemy_to_zero_the_winner_is_decided_and_nothing_else_can_be_played() -> void:
	var battle := _create([ManaColor.RED, ManaColor.RED, ManaColor.BLUE], [ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE], 4)

	battle.play(PlayRequest.new(BASIC_ATTACK_ID, [_mana_id(battle, 0)]))

	assert_eq(battle.enemy.hp, 0)
	assert_eq(battle.winner, Side.HERO)
	assert_false(battle.play(PlayRequest.new(WARD_ID, [_mana_id(battle, 1)])).is_ok())
