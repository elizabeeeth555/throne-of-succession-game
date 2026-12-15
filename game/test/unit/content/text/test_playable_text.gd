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
	["chain_blade", false, "4ダメージ。この自ターンに別のカードが敵のHPかバリアを削っていれば7ダメージ"],
	["chain_blade", true, "6ダメージ。この自ターンに別のカードが敵のHPかバリアを削っていれば9ダメージ"],
	["finisher", false, "4＋使用前に使った別のカード1枚につき4ダメージ"],
	["finisher", true, "7＋使用前に使った別のカード1枚につき4ダメージ"],
	["king_cleave", false, "18ダメージ"],
	["king_cleave", true, "22ダメージ"],
	["ignite", false, "1ダメージ。次のカードで支払った赤1個を選んで返却（自ターン終了まで）"],
	["ignite", true, "3ダメージ。次のカードで支払った赤1個を選んで返却（自ターン終了まで）"],
	["intercept", false, "バリア5。次の敵ターンに直接攻撃を吸収した分を、敵のバリアを無視して反撃（累計8まで）"],
	["intercept", true, "バリア7。次の敵ターンに直接攻撃を吸収した分を、敵のバリアを無視して反撃（累計9まで）"],
	["barrier_release", false, "使用直前の全バリアを消費し、8＋消費した量のダメージ"],
	["barrier_release", true, "使用直前の全バリアを消費し、11＋消費した量のダメージ"],
	["barrier_extend", false, "バリア3。次の敵ターン終了時の残りバリアを、次の自ターンへ持ち越す"],
	["barrier_extend", true, "バリア5。次の敵ターン終了時の残りバリアを、次の自ターンへ持ち越す"],
	["shield_bash", false, "3＋現在のバリアの半分のダメージ（合計10まで。バリアは消費しない）"],
	["shield_bash", true, "5＋現在のバリアの半分のダメージ（合計12まで。バリアは消費しない）"],
	["zanshin", false, "迎撃の待機中だけ使える。次の敵ターン終了時の迎撃の残り反撃量を、次の自ターンの最初の正の直接ダメージに加算"],
	["zanshin", true, "迎撃の待機中だけ使える。次の敵ターン終了時の迎撃の残り反撃量＋2を、次の自ターンの最初の正の直接ダメージに加算"],
	["deprive", false, "5ダメージ。敵のマナプールの1個を選んで破壊（空ならバリア4）"],
	["deprive", true, "8ダメージ。敵のマナプールの1個を選んで破壊（空ならバリア4）"],
	["tenjin", false, "任意のマナを追加で支払える。追加0〜3個で10／18／25／31ダメージ、以降は1個につき＋6。追加2個以上なら、削った敵バリアの50%をHPへの追加ダメージ"],
	["tenjin", true, "任意のマナを追加で支払える。追加0〜3個で10／18／25／31ダメージ、以降は1個につき＋6。追加2個以上なら、削った敵バリアの100%をHPへの追加ダメージ"],
	["warfire", false, "自ターン中、以後の攻撃カードの直接ダメージ＋3"],
	["warfire", true, "自ターン中、以後の攻撃カードの直接ダメージ＋3（攻撃カードを使うごとに加算＋1）"],
	["mirror_realm", false, "次の敵ターンの最初の直接攻撃を完全に無効にし、その量（最大15）を次の自ターンの最初の攻撃カードのダメージに加算"],
	["mirror_realm", true, "次の敵ターンの最初の直接攻撃を完全に無効にし、その量（上限なし）を次の自ターンの最初の攻撃カードのダメージに加算"],
	["guardian_oath", false, "バリア3。自ターン中、以後に別のカードを使うごとにバリア2"],
	["guardian_oath", true, "バリア3。自ターン中、以後に別のカードを使うごとにバリア2。自ターン終了時の現バリアの半分を通常ダメージ"],
	["bombard", false, "敵の現在の袋の、爆弾でない1個を爆弾にする（爆弾は2個まで）。爆弾は抽選枠を1つ消費して爆発し、5ダメージ（バリアが先に軽減）"],
	["bombard", true, "敵の現在の袋の、爆弾でない1個を爆弾にする（爆弾は2個まで）。爆弾は抽選枠を1つ消費して爆発し、8ダメージ（バリアが先に軽減）"],
	["reorganize", false, "自分の袋から2個をランダムに提示。1個を選んで赤・青・黄の1色に変える（この戦闘の補充にも反映）"],
	["reorganize", true, "自分の袋から3個をランダムに提示。1個を選んで赤・青・黄の1色に変える（この戦闘の補充にも反映）"],
	["tune", false, "使わない未使用のマナ1個を別の色に変え、袋から1個を即時に引く"],
	["tune", true, "使わない未使用のマナ1個を別の色に変え、袋から1個を即時に引く。引く前に赤・青・黄・白から色を指定する"],
	["three_colors", false, "この自ターンに赤・青・黄をすべて払った後だけ使える。15ダメージ。自分の袋の通常色1個を白にする（次の補充で解除）"],
	["three_colors", true, "この自ターンに赤・青・黄をすべて払った後だけ使える。20ダメージ。自分の袋の通常色1個を白にする（この戦闘の補充でも白のまま）"],
]


func test_the_effect_sentence_of_a_card_is_made_from_the_effect_values() -> void:
	for case in _card_effects:
		var card := CardInstance.new(1, CardCatalog.get_definition(case[0]), case[1])

		assert_eq(PlayableText.describe(card), case[2], "%s %s" % [case[0], case[1]])


func test_every_card_in_the_catalog_has_an_effect_sentence_normal_and_upgraded() -> void:
	for definition in CardCatalog.all():
		assert_ne(PlayableText.describe(CardInstance.new(1, definition, false)), "", definition.id)
		assert_ne(PlayableText.describe(CardInstance.new(1, definition, true)), "", definition.id)


func test_the_name_of_a_card_is_the_display_name() -> void:
	assert_eq(PlayableText.name_of(CardInstance.new(1, CardCatalog.basic_attack, false)), "基本攻撃")
	assert_eq(PlayableText.name_of(CardInstance.new(1, CardCatalog.basic_attack, true)), "基本攻撃＋")


func test_a_unique_action_has_no_name_so_its_cost_and_effect_sentence_is_the_name() -> void:
	var cases: Array = [["soot_blade_sentry.strike", "赤1：6ダメージ"], ["soot_blade_sentry.guard", "青1：バリア3"]]
	for case in cases:
		for playable in EnemyCatalog.soot_blade_sentry.setup.playables:
			if (playable as EnemyAction).id == case[0]:
				assert_eq(PlayableText.name_of(playable), case[1])


func test_every_unique_action_of_the_normal_enemies_has_a_sentence() -> void:
	var expected: Dictionary = {
		"faded_hexer.strike": "赤1：7ダメージ",
		"faded_hexer.guard": "青1：バリア5",
		"faded_hexer.hex": "黄1：3ダメージ＋プール1個破壊",
		"faded_hexer.hex_surge": "赤＋黄：11ダメージ＋プール1個破壊",
		"ash_wall_warden.smash": "赤2：10ダメージ",
		"ash_wall_warden.brace": "赤＋青：6ダメージ＋バリア2",
		"ash_wall_warden.wall": "青2：バリア6",
		"rust_executioner.execute": "赤2：12ダメージ",
	}
	var found: Dictionary = {}
	for definition in [EnemyCatalog.faded_hexer, EnemyCatalog.ash_wall_warden, EnemyCatalog.rust_executioner]:
		for playable in definition.setup.playables:
			found[(playable as EnemyAction).id] = PlayableText.name_of(playable)
	assert_eq(found, expected)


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
	for case in [[IgnitePending.new(), "点火の返却"], [BarrierCarryPending.new(), "結界展延"], [InterceptPending.new(8), "迎撃"], [ZanshinPending.new(), "残心"],
			[ZanshinBonusPending.new(3), "残心の加算"], [WarfirePending.new(3), "戦火"], [MirrorRealmPending.new(15), "鏡界"],
			[MirrorSavedPending.new(5), "鏡界の保存"], [GuardianOathPending.new(2), "守護の誓い"], [ReflectiveArmorPending.new(), "反照の鎧"],
			[ReflectionPending.new(5), "反照"], [BellRitualPending.new(), "砕鐘の儀の状態"]]:
		assert_eq(PendingEffectText.describe(case[0]), case[1])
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


func test_the_elite_traits_have_names_sentences_and_states() -> void:
	var armor := ReflectiveArmorTrait.new()
	var ritual := BellRitualTrait.new()
	var guard := Battle.start(S.setup(), EnemyCatalog.black_glass_guard.setup, S.ScriptedRandom.new())
	var priest := Battle.start(S.setup(), EnemyCatalog.ash_bell_priest.setup, S.ScriptedRandom.new())

	assert_eq(TraitText.name_of(armor), "反照の鎧")
	assert_eq(TraitText.name_of(ritual), "砕鐘の儀")
	assert_true(TraitText.describe(armor).contains("上限6"))
	assert_true(TraitText.describe(ritual).contains("バリア20"))
	assert_eq(TraitText.state_of(armor, guard.enemy), "反照なし")
	assert_eq(TraitText.state_of(ritual, priest.enemy), "蓄力0／3　削られたバリア0／20")
	assert_true(TraitText.shows_state_outside_owner_turn(armor))
	assert_true(TraitText.shows_state_outside_owner_turn(ritual))
	assert_false(TraitText.shows_state_outside_owner_turn(RoyalCommandTrait.create(2)))

	guard.enemy.try_add_pending_effect(ReflectionPending.new(5))
	assert_eq(TraitText.state_of(armor, guard.enemy), "反照3（次の最初の攻撃に+9）")


func test_the_elite_actions_have_sentences() -> void:
	var texts: Array = EnemyCatalog.ash_bell_priest.setup.playables.map(func(p: Playable) -> String: return PlayableText.describe(p))

	assert_eq(texts, ["6＋蓄力×12ダメージ。解決後に蓄力0", "4ダメージ＋蓄力1"])
