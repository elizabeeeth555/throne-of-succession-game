extends GutTest
## 数値だけのカードの共通効果。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const P = preload("res://test/unit/core/combat/pending_effect_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


func test_damage_and_barrier_cannot_be_negative_in_the_normal_or_upgraded_value() -> void:
	var cases: Array = [[-1, 0, 0, 0], [0, -1, 0, 0], [0, 0, -1, 0], [0, 0, 0, -1]]
	for c in cases:
		assert_null(FixedEffect.create(Upgradable.new(c[0], c[1]), Upgradable.new(c[2], c[3])), str(c))
	assert_push_error_count(cases.size())


func test_unspecified_values_are_zero() -> void:
	var effect := FixedEffect.create()

	assert_eq([effect.damage.normal, effect.damage.upgraded, effect.barrier.normal, effect.barrier.upgraded], [0, 0, 0, 0])


# 0の値は適用しない。バリアだけのカードは0のダメージを与えた扱い（履歴・受けたダメージの通知）にならず、
# ダメージだけのカードはバリアを得た扱いにならない。
func test_a_value_of_zero_for_damage_or_barrier_is_not_applied() -> void:
	var ward := C.instance(1, CardCatalog.ward)
	var slash := C.instance(2, CardCatalog.slash)
	var battle: Battle = C.hero_turn([ward, slash], [ManaColor.BLUE, ManaColor.RED], [], S.HP, null, {})
	var log: Array = []
	battle.enemy.try_add_pending_effect(P.DamageRecordingPending.new("test_record", log))

	C.play(battle, ward, [ManaColor.BLUE])

	assert_eq(log.size(), 0)
	assert_eq(battle.hero.turn_record.plays[0].body_damage.size(), 0)
	assert_eq(battle.hero.turn_record.barrier_gained, 4)

	C.play(battle, slash, [ManaColor.RED])

	assert_eq(log.size(), 1)
	assert_eq(battle.hero.turn_record.plays[1].body_damage.size(), 1)
	assert_true(battle.hero.turn_record.plays[1].body_damage[0].equals(DamageResult.new(0, 5, 0)))
	assert_eq(battle.hero.turn_record.barrier_gained, 4)


func test_a_choice_is_refused_and_the_request_with_a_choice_is_illegal_without_changing_the_state() -> void:
	var slash := C.instance(1, CardCatalog.slash)
	var battle: Battle = C.hero_turn([slash], [ManaColor.RED])
	var red: int = battle.hero.available_mana[0].id
	var before: String = S.snapshot(battle)

	assert_false(battle.can_play(PlayRequest.new(slash.key, [red] as Array[int], "unexpected")))
	assert_false(battle.play(PlayRequest.new(slash.key, [red] as Array[int], "unexpected")).is_ok())
	assert_eq(S.snapshot(battle), before)

	assert_true(battle.play(PlayRequest.new(slash.key, [red] as Array[int])).is_ok())
	assert_eq(battle.enemy.hp, S.HP - 5)
