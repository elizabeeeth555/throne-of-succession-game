extends GutTest
## エリート2種の出現（SPEC M4-ENEMY-002）：等確率の抽選、入場前に敵名を確認できる（移動確認）、戦闘前の保存→復元で敵と種が変わらない。

const SEEDS: int = 300


## エリート戦のマスがあれば必ずそこへ進み、通常戦・イベントは飛ばして、ランの途中でエリート戦に入った時点で [敵ID, マスの敵ID] を返す。なければ空。
func _enter_elite(seed_value: int) -> Dictionary:
	var run: RunState = RunState.start(Hero.create(CardStyle.POWER, "テストの英雄", "test_portrait"), HeroLoadout.kit(CardStyle.POWER), EnemyRoster.encounters, seed_value)
	while run.phase != RunPhase.ENDED and (run.current == null or run.current.row < RunMap.LAST_ROW):
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == MapNodeKind.ELITE_BATTLE:
				node = candidate
		assert_eq(run.move_to(node.id, EnemyRoster.encounters), "")
		if run.phase == RunPhase.BATTLE:
			if node.kind == MapNodeKind.ELITE_BATTLE:
				return {"run": run, "node": node}
			assert_eq(run.finish_battle_hp(run.hp, 0), "")
			if run.phase == RunPhase.REWARD:
				assert_eq(run.skip_reward(), "")
		elif run.phase == RunPhase.EVENT:
			assert_eq(run.finish_event(), "")
	return {}


func test_the_elite_is_one_of_the_two_and_fights_as_itself_with_the_enemy_shown_on_the_map() -> void:
	var seen: Dictionary = {}
	for seed_value in range(1, SEEDS + 1):
		var entered: Dictionary = _enter_elite(seed_value)
		assert_false(entered.is_empty(), "seed %d" % seed_value)
		var run: RunState = entered["run"]
		var node: MapNode = entered["node"]

		# 入る前にマップへ出ていた敵と、戦闘の敵が同じ。
		assert_eq(run.current_encounter.enemy, node.enemy)
		assert_true(EnemyRoster.encounters.elites.has(node.enemy))
		var result: EnemyForBattle = EnemyCatalog.for_battle(node.enemy)
		assert_false(result.is_substitute)
		assert_eq(result.definition.name, EnemyRoster.name_of(node.enemy))
		seen[node.enemy] = seen.get(node.enemy, 0) + 1

	# 等確率：両方出て、極端に偏らない。
	assert_eq(seen.size(), 2)
	for count in seen.values():
		assert_between(float(count) / float(SEEDS), 0.35, 0.65)


func test_saving_and_restoring_before_the_elite_battle_keeps_the_enemy_and_the_seed() -> void:
	for seed_value in range(1, 31):
		var entered: Dictionary = _enter_elite(seed_value)
		var run: RunState = entered["run"]

		var loaded: RunSaveLoad = RunSave.read(RunSave.write(run), SaveContent.current())

		assert_eq(loaded.status, RunSaveStatus.LOADED)
		assert_true(loaded.run.current_encounter.equals(run.current_encounter))
		assert_eq(loaded.run.current_encounter.enemy, entered["node"].enemy)
		# 同じ敵・同じ種からは、同じ戦闘の開始状態（敵の抽選順の公開も同じ）になる。
		var definition: EnemyDefinition = EnemyCatalog.for_battle(loaded.run.current_encounter.enemy).definition
		var hero_setup: CombatantSetup = loaded.run.create_hero_setup(CardCatalog.get_definition)
		var first := Battle.start(hero_setup, definition.setup, DeterministicRandom.from_seed(loaded.run.current_encounter.seed_value))
		var again := Battle.start(hero_setup, definition.setup, DeterministicRandom.from_seed(run.current_encounter.seed_value))
		assert_eq(first.enemy.bag.upcoming_sequence(), again.enemy.bag.upcoming_sequence())
		assert_eq(first.enemy.barrier, again.enemy.barrier)
		assert_eq(first.enemy.pending_effects.size(), again.enemy.pending_effects.size())
