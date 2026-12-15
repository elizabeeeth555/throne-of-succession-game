extends GutTest
## 画面に出す短い語（流派・種類・色・マナ・マス・ランの終わり方・プレイ時間）。

# 期待値はSPECと承認済みモックの語から独立に書く。


func test_style_names() -> void:
	assert_eq(GameText.style(CardStyle.POWER), "力")
	assert_eq(GameText.style(CardStyle.GUARD), "護")
	assert_eq(GameText.style(CardStyle.TECHNIQUE), "技")
	assert_eq(GameText.style(CardStyle.COMMON), "共通")


func test_node_kind_names(params = use_parameters([
	[MapNodeKind.NORMAL_BATTLE, "通常戦"],
	[MapNodeKind.ELITE_BATTLE, "エリート戦"],
	[MapNodeKind.KING_BATTLE, "王戦"],
	[MapNodeKind.CARD_ACQUISITION, "カード獲得"],
	[MapNodeKind.MANA_WORKSHOP, "マナ工房"],
	[MapNodeKind.INSCRIPTION_WORKSHOP, "刻印工房"],
	[MapNodeKind.MERCHANT, "行商人"],
	[MapNodeKind.HEALING_SPRING, "治癒の泉"],
	[MapNodeKind.KINGS_GATE, "王門の支度場"],
])) -> void:
	assert_eq(GameText.node_kind(params[0]), params[1])


func test_row_is_zero_padded_and_the_king_row_is_named() -> void:
	assert_eq(GameText.row(1), "01")
	assert_eq(GameText.row(8), "08")
	assert_eq(GameText.row(RunMap.LAST_ROW), "13")
	assert_eq(GameText.row(RunMap.KING_ROW), "王戦")


func test_outcome_names() -> void:
	assert_eq(GameText.outcome(RunOutcome.VICTORY), "勝利")
	assert_eq(GameText.outcome(RunOutcome.DEFEAT), "敗北")
	assert_eq(GameText.outcome(RunOutcome.MUTUAL_DEFEAT), "敗北（相打ち）")
	assert_eq(GameText.outcome(RunOutcome.RETIRED), "リタイア")


func test_play_time_is_hours_minutes_seconds_and_truncates_below_one_second() -> void:
	var second: int = RunState.TICKS_PER_SECOND
	assert_eq(GameText.play_time(0), "0:00:00")
	assert_eq(GameText.play_time(second - 1), "0:00:00")
	assert_eq(GameText.play_time(12 * 60 * second + 34 * second), "0:12:34")
	assert_eq(GameText.play_time(3600 * second + 5 * 60 * second + 7 * second + second / 2), "1:05:07")
	# 24時間を超えても時間は桁上げしない。
	assert_eq(GameText.play_time(100 * 3600 * second), "100:00:00")


func test_card_kind_color_and_slot_names() -> void:
	assert_eq(GameText.card_kind(CardKind.ATTACK), "攻撃")
	assert_eq(GameText.card_kind(CardKind.DEFENSE), "防御")
	assert_eq(GameText.card_kind(CardKind.SUPPORT), "補助")
	assert_eq(GameText.color(ManaColor.RED), "赤")
	assert_eq(GameText.color(ManaColor.BLUE), "青")
	assert_eq(GameText.color(ManaColor.YELLOW), "黄")
	assert_eq(GameText.slot(CostSlot.ANY), "任意")
	assert_eq(GameText.slot(CostSlot.YELLOW), "黄")


func test_mana_names_mark_carried_mana() -> void:
	assert_eq(GameText.mana(Mana.new(3, ManaColor.RED, false)), "赤")
	assert_eq(GameText.mana(Mana.new(3, ManaColor.RED, true)), "赤（持越）")
	assert_eq(GameText.mana_kind(ManaKind.new(ManaColor.BLUE, true)), "青（持越）")
	assert_eq(GameText.mana_with_id(Mana.new(3, ManaColor.RED, false)), "赤#3")
	assert_eq(GameText.mana_with_id(Mana.new(3, ManaColor.RED, true)), "赤#3持")


func test_mana_list_joins_with_a_middle_dot_and_says_none_when_empty() -> void:
	var none: Array[Mana] = []
	var two: Array[Mana] = [Mana.new(1, ManaColor.RED), Mana.new(2, ManaColor.BLUE, true)]
	assert_eq(GameText.mana_list(none), "なし")
	assert_eq(GameText.mana_list(two), "赤・青（持越）")


func test_expiry_names() -> void:
	assert_eq(GameText.expiry(PendingEffectExpiry.OWNER_NEXT_TURN_START), "持ち主の次の自ターン開始まで")
	assert_eq(GameText.expiry(PendingEffectExpiry.NEXT_OPPONENT_TURN_END), "直後の相手ターン終了まで")
	assert_eq(GameText.expiry(PendingEffectExpiry.OWNER_NEXT_TURN_END), "持ち主の次の自ターン終了まで")
	assert_eq(GameText.expiry(PendingEffectExpiry.OWNER_TURN_END), "持ち主の自ターン終了まで")
	assert_eq(GameText.expiry(PendingEffectExpiry.NEVER), "戦闘の間ずっと")


func test_choice_prompt_titles() -> void:
	assert_eq(GameText.choice_prompt(ChoicePromptKind.RETURN_PAID_RED), "点火：返却する赤を選ぶ")
	assert_eq(GameText.choice_prompt(ChoicePromptKind.DESTROY_ENEMY_POOL_MANA), "剥奪：破壊する敵のマナを選ぶ")
