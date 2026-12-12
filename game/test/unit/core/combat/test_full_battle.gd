extends GutTest
## 5ルールを通しで動かす確認。双方を同じ単純な手順で操作し、決着まで進むことを確かめる。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")


func test_a_battle_with_a_fixed_seed_reaches_a_decision_with_legal_operations_only() -> void:
	for seed_value in range(1, 21):
		var battle: Battle = S.create([], [], S.HP, S.HP, DeterministicRandom.from_seed(seed_value))
		var steps: int = 0
		while steps < 500 and not battle.is_over():
			steps += 1
			if not S.try_play_first_playable(battle):
				# 未使用の当ターン抽選分を前から最大2個保存する。
				var save: Array[int] = []
				for mana in battle.active.available_mana:
					if not mana.is_carried and save.size() < S.MAX_POOL_SIZE:
						save.append(mana.id)
				assert_eq(battle.end_turn(save), "")
			for side in [battle.hero, battle.enemy]:
				assert_between(side.hp, 0, S.HP)
				assert_true(side.pool.size() <= S.MAX_POOL_SIZE)
				assert_true(side.available_mana.size() <= S.DRAW_COUNT + S.MAX_POOL_SIZE)
		assert_true(battle.is_over(), "seed %d で決着しなかった" % seed_value)
		var loser: Combatant = battle.get_combatant(Side.other(battle.winner))
		assert_eq(loser.hp, 0)
