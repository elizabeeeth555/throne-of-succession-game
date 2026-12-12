extends GutTest
## カードの種類ID・定義・個体・強化で変わる値の組。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")


func test_card_id_is_lowercase_start_and_words_joined_by_single_underscores(value: String = use_parameters(["slash", "heavy_blow", "a1", "tier2_card3"])) -> void:
	assert_true(CardId.is_valid(value))


func test_strings_not_matching_the_card_id_format_are_invalid(
		value: String = use_parameters(["", "Slash", "heavy-blow", "1st", "_slash", "斬撃", "slash ", "slash\n", "slash\r\n", "heavy__blow", "heavy_blow_", "heavy_Blow"])) -> void:
	assert_false(CardId.is_valid(value))


func test_enemy_id_and_pending_effect_key_use_the_same_format() -> void:
	assert_true(EnemyId.is_valid("soot_blade_sentry"))
	assert_false(EnemyId.is_valid("Soot"))
	assert_true(PendingEffectKey.is_valid("basic_support"))
	assert_false(PendingEffectKey.is_valid("basic__support"))


func test_upgradable_picks_the_value_by_whether_upgraded() -> void:
	var value := Upgradable.new(4, 6)

	assert_eq(value.get_value(false), 4)
	assert_eq(value.get_value(true), 6)


func _define(id: String = "sample", card_name: String = "定義", kind: int = CardKind.ATTACK, style: int = CardStyle.COMMON, effect: CardEffect = null) -> CardDefinition:
	var cost: Array[int] = [CostSlot.RED]
	return CardDefinition.create(id, card_name, kind, style, cost, effect if effect != null else S.DamageAndBarrierEffect.new(1, 0))


func test_definition_requires_a_card_id() -> void:
	assert_null(_define(""))
	assert_push_error_count(1)


func test_definition_cannot_be_made_with_undefined_kind_style_or_blank_name() -> void:
	assert_null(_define("sample", "定義", 99))
	assert_null(_define("sample", "定義", CardKind.ATTACK, 99))
	assert_null(_define("sample", " "))
	assert_push_error_count(3)


func test_definition_requires_an_effect() -> void:
	var cost: Array[int] = [CostSlot.RED]
	assert_null(CardDefinition.create("sample", "定義", CardKind.ATTACK, CardStyle.COMMON, cost, null))
	assert_push_error_count(1)


func test_definition_keeps_what_it_was_given_and_cost_is_read_only() -> void:
	var definition: CardDefinition = _define()

	assert_eq(definition.id, "sample")
	assert_eq(definition.cost, [CostSlot.RED])
	assert_true(definition.cost.is_read_only())


func test_upgraded_instance_gets_the_mark_in_its_name() -> void:
	var normal := CardInstance.new(1, _define(), false)
	var upgraded := CardInstance.new(2, _define(), true)

	assert_eq(normal.name, "定義")
	assert_eq(upgraded.name, "定義＋")
	assert_eq(upgraded.usage_limit, UsageLimit.ONCE_PER_TURN)
