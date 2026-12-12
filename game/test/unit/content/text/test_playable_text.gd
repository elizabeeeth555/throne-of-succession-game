extends GutTest
## カード・固有行動・待機効果・特性の表示用の短い文。文は効果のパラメータから作るので、数値を直せば表示もそろう。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const P = preload("res://test/unit/core/combat/pending_effect_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

# 期待値はSPECの表の数値から独立に書く。[種類ID, 強化済みか, 文]
var _card_effects: Array = [
	["basic_attack", false, "4ダメージ"],
	["basic_attack", true, "6ダメージ"],
	["basic_defense", false, "バリア3"],
	["basic_defense", true, "バリア5"],
	["basic_support", false, "次のカードのダメージ・バリア+2"],
	["basic_support", true, "次のカードのダメージ・バリア+3"],
	["slash", false, "5ダメージ"],
	["heavy_blow", false, "11ダメージ"],
	["ward", false, "バリア4"],
	["power_strike", false, "9ダメージ"],
	["power_strike", true, "12ダメージ"],
	["parry", false, "バリア3。次の敵ターンに直接攻撃を吸収したら、次の自ターンに1個追加で引く"],
	["parry", true, "バリア5。次の敵ターンに直接攻撃を吸収したら、次の自ターンに1個追加で引く"],
	["branch_art", false, "任意枠が赤：8ダメージ／青：バリア7／黄：4ダメージ＋バリア3＋1個引く"],
	["branch_art", true, "任意枠が赤：11ダメージ／青：バリア10／黄：6ダメージ＋バリア4＋1個引く"],
	["amplify", false, "次のダメージを1.5倍（切り捨て）。次の自ターン終了まで"],
	["amplify", true, "次のダメージを1.8倍（切り捨て）。次の自ターン終了まで"],
]


func test_the_effect_sentence_of_a_card_is_made_from_the_effect_values() -> void:
	for case in _card_effects:
		var card := CardInstance.new(1, CardCatalog.get_definition(case[0]), case[1])

		assert_eq(PlayableText.describe(card), case[2], "%s %s" % [case[0], case[1]])


func test_every_card_in_the_catalog_has_an_effect_sentence() -> void:
	for definition in CardCatalog.all():
		assert_ne(PlayableText.describe(CardInstance.new(1, definition, false)), "", definition.id)


func test_the_name_of_a_card_is_the_display_name() -> void:
	assert_eq(PlayableText.name_of(CardInstance.new(1, CardCatalog.basic_attack, false)), "基本攻撃")
	assert_eq(PlayableText.name_of(CardInstance.new(1, CardCatalog.basic_attack, true)), "基本攻撃＋")


func test_a_unique_action_has_no_name_so_its_cost_and_effect_sentence_is_the_name() -> void:
	var cases: Array = [["soot_blade_sentry.strike", "赤1：6ダメージ"], ["soot_blade_sentry.guard", "青1：バリア3"]]
	for case in cases:
		for playable in EnemyCatalog.soot_blade_sentry.setup.playables:
			if (playable as EnemyAction).id == case[0]:
				assert_eq(PlayableText.name_of(playable), case[1])


func test_an_effect_with_both_damage_and_barrier_writes_both() -> void:
	var action := EnemyAction.create("test_enemy.both", CardKind.ATTACK, [CostSlot.RED, CostSlot.BLUE] as Array[int], FixedEffect.create(Upgradable.new(6, 6), Upgradable.new(2, 2)))

	assert_eq(PlayableText.describe(action), "6ダメージ＋バリア2")


func test_the_cost_sentence_follows_the_printed_order() -> void:
	var cases: Array = [
		[[CostSlot.RED], "赤1"],
		[[CostSlot.RED, CostSlot.RED], "赤2"],
		[[CostSlot.RED, CostSlot.ANY], "赤＋任意"],
		[[CostSlot.YELLOW, CostSlot.ANY], "黄＋任意"],
		[[CostSlot.YELLOW, CostSlot.BLUE], "黄＋青"],
		[[], "なし"],
	]
	for case in cases:
		var cost: Array[int] = []
		cost.assign(case[0])
		assert_eq(PlayableText.cost_text(cost), case[1])


func test_an_effect_that_cannot_be_described_has_no_sentence() -> void:
	var cost: Array[int] = [CostSlot.RED]
	var definition := CardDefinition.create("test_unknown", "テスト", CardKind.ATTACK, CardStyle.COMMON, cost, S.DamageAndBarrierEffect.new(1, 0))

	assert_eq(PlayableText.describe(CardInstance.new(1, definition, false)), "")
	assert_push_error_count(1)


func test_the_short_names_of_pending_effects() -> void:
	assert_eq(PendingEffectText.describe(BasicSupportPending.new(2)), "基本補助")
	assert_eq(PendingEffectText.describe(AmplifyPending.new(150)), "増幅")
	assert_eq(PendingEffectText.describe(ParryWatchPending.new()), "受け流しの監視")
	assert_eq(PendingEffectText.describe(ParryExtraDrawPending.new()), "受け流しの追加抽選")
	assert_eq(PendingEffectText.describe(P.TestPending.new("test_pending")), "")
	assert_push_error_count(1)


func test_the_name_effect_sentence_and_state_sentence_of_the_royal_command() -> void:
	var command := RoyalCommandTrait.create(2)
	var builder := Builder.new()
	builder.active_side = Side.ENEMY
	builder.enemy = Builder.CombatantState.new({"traits": [command], "available": [ManaColor.BLUE]})
	var battle: Battle = builder.build()

	assert_eq(TraitText.name_of(command), "王の号令")
	assert_eq(TraitText.describe(command), "防御カードの後、最初の攻撃カードでバリア2（1ターン1回）")
	assert_eq(TraitText.state_of(command, battle.enemy), "防御カード待ち")

	C.play(battle, S.blue1_barrier6, [ManaColor.BLUE])
	assert_eq(TraitText.state_of(command, battle.enemy), "次の攻撃カードで発動")


func test_a_trait_that_cannot_be_described_has_no_name_or_sentence_and_no_state() -> void:
	var unknown := CombatantTrait.new()

	assert_eq(TraitText.name_of(unknown), "")
	assert_eq(TraitText.describe(unknown), "")
	assert_null(TraitText.state_of(unknown, S.create().hero))
	assert_push_error_count(2)
