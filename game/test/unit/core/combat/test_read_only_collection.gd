extends GutTest
## 公開コレクションは、外から書き換えても内部の状態は変わらない。
## 定義・構成のような不変のものは読み取り専用の配列、状態を表すもの（使えるマナ・プール・履歴）は読み取り専用の写しで渡す。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")


func test_available_mana_and_pool_cannot_be_changed_from_outside() -> void:
	var battle: Battle = S.create()
	# 英雄が1個保存して手番を終えると、英雄のプールと敵の使えるマナの両方に中身がある。
	battle.end_turn([battle.hero.available_mana[0].id])

	_assert_cannot_modify(battle.enemy.available_mana)
	_assert_cannot_modify(battle.hero.pool)
	assert_eq(battle.enemy.available_mana.size(), S.DRAW_COUNT)
	assert_eq(battle.hero.pool.size(), 1)
	assert_engine_error_count(6)


func test_refill_composition_cannot_be_changed_from_outside() -> void:
	var battle: Battle = S.create()

	_assert_cannot_modify(battle.hero.bag.refill_composition)

	assert_eq(battle.hero.bag.refill_composition, S.STANDARD_BAG)
	assert_engine_error_count(3)


func test_printed_cost_and_hand_cannot_be_changed_from_outside() -> void:
	var battle: Battle = S.create()

	_assert_cannot_modify(S.red2_damage14.cost)
	_assert_cannot_modify(battle.hero.playables)

	assert_eq(S.red2_damage14.cost, [CostSlot.RED, CostSlot.RED])
	assert_eq(battle.hero.playables, S.hand())
	assert_engine_error_count(6)


func test_history_cannot_be_changed_from_outside() -> void:
	var battle: Battle = S.create()
	battle.play(PlayRequest.new(S.red1_damage6.id, S.ids(battle, [ManaColor.RED])))

	_assert_cannot_modify(battle.hero.turn_record.plays)
	var play: PlayRecord = battle.hero.turn_record.plays[0]
	_assert_cannot_modify(play.paid)
	_assert_cannot_modify(play.body_damage)

	assert_eq(battle.hero.turn_record.plays.size(), 1)
	assert_engine_error_count(9)


## 配列が読み取り専用で、変更操作を拒否し（変更操作1回につきエンジンのエラーが1件出る）、中身が変わらないこと。
func _assert_cannot_modify(collection: Array) -> void:
	assert_false(collection.is_empty())
	var before: Array = collection.duplicate()
	assert_true(collection.is_read_only())
	collection.append(before[0])
	collection.clear()
	collection.remove_at(0)
	assert_eq(collection, before)
