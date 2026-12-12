extends GutTest
## 合法性の判定（合法な支払い・対象・追加選択を確定してから消費）：共通の判定と効果ごとの判定の2層。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")

## テスト用の固有の選択：色を1つ指定する（選択は ManaColor の整数）。
const OTHER_CHOICE: String = "other"


## 固有の選択（色）を必須とし、指定した色のマナが支払い以外に残っていることを固有の合法性の条件にする効果。
## 判定が呼ばれた回数と、受け取った使用の内容を記録する。
class ColorChoiceEffect extends CardEffect:
	var find_error_calls: int = 0
	var last_checked: Usage = null

	func find_error(usage: Usage) -> String:
		find_error_calls += 1
		last_checked = usage
		if typeof(usage.choice) != TYPE_INT:
			return "色の指定が必要です。"
		for mana in usage.user.available_mana:
			if not usage.paid.has(mana) and mana.color == usage.choice:
				return ""
		return "指定した色のマナが残っていません。"

	func resolve(_usage: Usage, context: EffectContext) -> void:
		context.deal_damage(1, DamageOrigin.DIRECT, DamageMitigation.NORMAL)


class NegativeDamageEffect extends CardEffect:
	func resolve(_usage: Usage, context: EffectContext) -> void:
		context.deal_damage(-1, DamageOrigin.DIRECT, DamageMitigation.NORMAL)


class NegativeBarrierEffect extends CardEffect:
	func resolve(_usage: Usage, context: EffectContext) -> void:
		context.gain_barrier(-1)


func _create() -> Dictionary:
	var effect := ColorChoiceEffect.new()
	var definition: CardDefinition = CardDefinition.create("test_yellow1_color_choice", "黄1・色指定", CardKind.SUPPORT, CardStyle.COMMON, [CostSlot.YELLOW], effect)
	var card := CardInstance.new(10, definition, false)
	var random := S.ScriptedRandom.new()
	var builder := Builder.new()
	var hand_cards: Array[Playable] = [S.red1_damage6, S.red2_damage14, S.blue1_barrier6, S.yellow_any_no_effect, card]
	builder.hero = Builder.CombatantState.new({"hand": hand_cards, "available": [ManaColor.YELLOW, ManaColor.RED, ManaColor.BLUE]})
	builder.random = random
	return {"battle": builder.build(), "card": card, "effect": effect, "random": random}


func test_effect_check_verifies_presence_type_and_content_of_the_choice() -> void:
	var c: Dictionary = _create()
	var battle: Battle = c["battle"]
	var card: CardInstance = c["card"]
	var yellow: Array[int] = S.ids(battle, [ManaColor.YELLOW])

	assert_false(battle.can_play(PlayRequest.new(card.id, yellow)))
	assert_false(battle.can_play(PlayRequest.new(card.id, yellow, OTHER_CHOICE)))
	# 黄は支払いに使うので、残っていない。
	assert_false(battle.can_play(PlayRequest.new(card.id, yellow, ManaColor.YELLOW)))
	assert_true(battle.can_play(PlayRequest.new(card.id, yellow, ManaColor.RED)))
	assert_true(battle.can_play(PlayRequest.new(card.id, yellow, ManaColor.BLUE)))


func test_effect_check_runs_only_for_plays_that_passed_the_common_check() -> void:
	var c: Dictionary = _create()
	var battle: Battle = c["battle"]
	var card: CardInstance = c["card"]
	var effect: ColorChoiceEffect = c["effect"]

	assert_false(battle.can_play(PlayRequest.new(card.id, S.ids(battle, [ManaColor.RED]), ManaColor.RED)))
	assert_false(battle.can_play(PlayRequest.new(card.id, [], ManaColor.RED)))
	assert_false(battle.can_play(PlayRequest.new(card.id, [999], ManaColor.RED)))
	assert_eq(effect.find_error_calls, 0)
	assert_true(battle.can_play(PlayRequest.new(card.id, S.ids(battle, [ManaColor.YELLOW]), ManaColor.RED)))
	assert_eq(effect.find_error_calls, 1)


func test_effect_check_receives_user_opponent_individual_ordered_payment_and_choice() -> void:
	var c: Dictionary = _create()
	var battle: Battle = c["battle"]
	var card: CardInstance = c["card"]
	var effect: ColorChoiceEffect = c["effect"]
	var yellow: Array[int] = S.ids(battle, [ManaColor.YELLOW])

	battle.can_play(PlayRequest.new(card.id, yellow, ManaColor.BLUE))

	var usage: Usage = effect.last_checked
	assert_not_null(usage)
	assert_eq(usage.user_side, Side.HERO)
	assert_same(usage.user, battle.hero)
	assert_same(usage.opponent, battle.enemy)
	assert_same(usage.used, card)
	assert_eq(S.ids_of(usage.paid), yellow)
	assert_eq(usage.choice, ManaColor.BLUE)


func test_check_changes_neither_state_nor_random_and_invalid_request_consumes_nothing() -> void:
	var c: Dictionary = _create()
	var battle: Battle = c["battle"]
	var card: CardInstance = c["card"]
	var random: S.ScriptedRandom = c["random"]
	var yellow: Array[int] = S.ids(battle, [ManaColor.YELLOW])
	var red: Array[int] = S.ids(battle, [ManaColor.RED])
	var before: String = S.snapshot(battle)
	var calls: int = random.calls
	var requests: Array[PlayRequest] = [
		PlayRequest.new(card.id, yellow, ManaColor.RED),
		PlayRequest.new(card.id, yellow),
		PlayRequest.new(card.id, yellow, ManaColor.YELLOW),
		PlayRequest.new(card.id, red, ManaColor.BLUE),
		PlayRequest.new(S.red1_damage6.id, red, OTHER_CHOICE),
		PlayRequest.new(S.red1_damage6.id, red),
	]

	for round in 3:
		for request in requests:
			battle.can_play(request)

	assert_eq(S.snapshot(battle), before)
	assert_eq(random.calls, calls)
	# 効果ごとの判定で不正になった要求は、共通の判定を通っていても何も消費しない。
	assert_false(battle.play(PlayRequest.new(card.id, yellow, ManaColor.YELLOW)).is_ok())
	assert_eq(S.snapshot(battle), before)
	assert_eq(random.calls, calls)
	assert_true(battle.play(PlayRequest.new(card.id, yellow, ManaColor.RED)).is_ok())
	assert_true(battle.hero.is_used(card.id))
	assert_eq(battle.enemy.hp, S.HP - 1)


func test_effect_cannot_deal_negative_damage_or_gain_negative_barrier(kind: String = use_parameters(["damage", "barrier"])) -> void:
	var effect: CardEffect = NegativeDamageEffect.new() if kind == "damage" else NegativeBarrierEffect.new()
	var definition: CardDefinition = CardDefinition.create("test_red1_negative", "赤1・負の値", CardKind.ATTACK, CardStyle.COMMON, [CostSlot.RED], effect)
	var card := CardInstance.new(10, definition, false)
	var builder := Builder.new()
	var hand_cards: Array[Playable] = [S.red1_damage6, S.red2_damage14, S.blue1_barrier6, S.yellow_any_no_effect, card]
	builder.hero = Builder.CombatantState.new({"hand": hand_cards, "available": [ManaColor.RED]})
	var battle: Battle = builder.build()

	battle.play(PlayRequest.new(card.id, S.ids(battle, [ManaColor.RED])))

	assert_push_error_count(1)
	assert_eq(battle.enemy.hp, S.HP)
	assert_eq(battle.hero.barrier, 0)
