extends GutTest
## 天尽（赤2＋任意追加。追加0/1/2/3個で10/18/25/31、以降1個+6。追加2個以上で削った敵バリアの50%（特殊強化は100%）をHPへ追加）。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


## 赤2と、追加に使う青を extra 個持たせて天尽を使う。
func _play(extra: int, upgraded: bool = false, enemy: Dictionary = {}, enemy_hp: int = 1000) -> Battle:
	var tenjin := C.instance(1, CardCatalog.tenjin, upgraded)
	var available: Array = [ManaColor.RED, ManaColor.RED]
	var extras: Array = []
	for i in extra:
		available.append(ManaColor.BLUE)
		extras.append(ManaColor.BLUE)
	var enemy_state := {"hp": enemy_hp}
	enemy_state.merge(enemy, true)
	var battle: Battle = C.versus([tenjin], available, {}, enemy_state)
	assert_true(C.play_with(battle, tenjin, [ManaColor.RED, ManaColor.RED], null, extras).is_ok())
	return battle


func test_the_damage_by_the_number_of_extra_payments() -> void:
	for case in [[0, 10], [1, 18], [2, 25], [3, 31], [4, 37], [5, 43], [6, 49]]:
		var battle := _play(case[0])

		assert_eq(1000 - battle.enemy.hp, case[1], "追加%d個" % case[0])


func test_the_extra_mana_are_spent_and_recorded_as_paid() -> void:
	var battle := _play(2)

	assert_eq(battle.hero.available_mana.size(), 0)
	assert_eq(battle.hero.turn_record.plays[0].paid.size(), 4)


func test_with_two_or_more_extras_half_the_barrier_it_reduced_goes_to_the_hp_ignoring_the_barrier() -> void:
	# 25ダメージのうち20をバリアが吸収し、HPへ5。吸収した20の50%＝10をHPへ追加。
	var battle := _play(2, false, {"barrier": 20}, 40)

	assert_eq(battle.enemy.hp, 40 - 5 - 10)
	assert_eq(battle.enemy.barrier, 0)


func test_the_conversion_rounds_down_and_uses_the_barrier_actually_reduced() -> void:
	# バリア7だけ吸収した。7の50%＝3.5→3。
	var battle := _play(2, false, {"barrier": 7}, 100)

	assert_eq(battle.enemy.hp, 100 - 18 - 3)


func test_the_special_upgrade_converts_100_percent() -> void:
	var battle := _play(2, true, {"barrier": 20}, 40)

	assert_eq(battle.enemy.hp, 40 - 5 - 20)


func test_with_fewer_than_two_extras_nothing_is_converted() -> void:
	var battle := _play(1, false, {"barrier": 10}, 40)

	# 18のうち10をバリアが吸収し、HPへ8。変換はない。
	assert_eq(battle.enemy.hp, 40 - 8)


func test_the_follow_up_damage_is_not_modified_by_a_pending_effect() -> void:
	var support := C.instance(1, CardCatalog.basic_support)
	var tenjin := C.instance(2, CardCatalog.tenjin)
	var battle: Battle = C.versus([support, tenjin], [ManaColor.YELLOW, ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.BLUE], {}, {"barrier": 20, "hp": 100})
	C.play(battle, support, [ManaColor.YELLOW])

	C.play_with(battle, tenjin, [ManaColor.RED, ManaColor.RED], null, [ManaColor.BLUE, ManaColor.BLUE])

	# 本体は25＋基本補助の2＝27（バリア20、HPへ7）。追加は20の50%＝10で、加算を受けない。
	assert_eq(battle.enemy.hp, 100 - 7 - 10)


func test_extra_payment_is_refused_for_other_cards_and_for_unavailable_or_duplicated_mana() -> void:
	var tenjin := C.instance(1, CardCatalog.tenjin)
	var slash := C.instance(2, CardCatalog.slash)
	var battle: Battle = C.versus([tenjin, slash], [ManaColor.RED, ManaColor.RED, ManaColor.BLUE])
	var reds: Array[int] = S.ids(battle, [ManaColor.RED, ManaColor.RED])
	var blue: int = S.ids(battle, [ManaColor.BLUE])[0]
	var before: String = S.snapshot(battle)

	assert_false(battle.play(PlayRequest.new(slash.key, [reds[0]] as Array[int], null, [blue] as Array[int])).is_ok())
	assert_false(battle.play(PlayRequest.new(tenjin.key, reds, null, [999] as Array[int])).is_ok())
	assert_false(battle.play(PlayRequest.new(tenjin.key, reds, null, [blue, blue] as Array[int])).is_ok())
	assert_false(battle.play(PlayRequest.new(tenjin.key, reds, null, [reds[0]] as Array[int])).is_ok())
	assert_eq(S.snapshot(battle), before)


func test_the_extra_payment_is_not_part_of_the_printed_cost_so_the_base_payment_is_enumerated_without_it() -> void:
	var tenjin := C.instance(1, CardCatalog.tenjin)
	var battle: Battle = C.versus([tenjin], [ManaColor.RED, ManaColor.RED, ManaColor.BLUE])

	var options: Array[PaymentOption] = PaymentOptions.options_for(battle, tenjin.key)

	assert_eq(options.size(), 1)
	assert_eq(options[0].payment.size(), 2)
	assert_true(CardCatalog.tenjin.effect.allows_extra_payment())
