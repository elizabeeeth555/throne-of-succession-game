extends GutTest
## EffectContext はカード効果の解決の間だけ有効。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


## 受け取ったコンテキストを保持する効果。
class ContextKeepingEffect extends CardEffect:
	var kept: EffectContext = null

	func resolve(_usage: Usage, context: EffectContext) -> void:
		kept = context
		context.deal_damage(1, DamageOrigin.DIRECT, DamageMitigation.NORMAL)


func test_using_a_kept_context_after_resolution_is_an_error_and_state_unchanged() -> void:
	var effect := ContextKeepingEffect.new()
	var definition: CardDefinition = CardDefinition.create("test_red1_keep_context", "赤1・コンテキスト保持", CardKind.ATTACK, CardStyle.COMMON, [CostSlot.RED], effect)
	var card := CardInstance.new(10, definition, false)
	var builder := Builder.new()
	var hand_cards: Array[Playable] = [S.red1_damage6, S.red2_damage14, S.blue1_barrier6, S.yellow_any_no_effect, card]
	builder.hero = Builder.CombatantState.new({"hand": hand_cards, "available": [ManaColor.RED]})
	var battle: Battle = builder.build()
	battle.play(PlayRequest.new(card.id, S.ids(battle, [ManaColor.RED])))
	assert_not_null(effect.kept)
	var before: String = S.snapshot(battle)

	effect.kept.deal_damage(S.HP, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
	effect.kept.gain_barrier(5)

	assert_push_error_count(2)
	assert_eq(S.snapshot(battle), before)
	assert_eq(battle.enemy.hp, S.HP - 1)
	assert_false(battle.is_over())
