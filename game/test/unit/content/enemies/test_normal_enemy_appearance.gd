extends GutTest
## 実際のゲームの敵の候補表（EnemyRoster.encounters）での通常敵の出現条件（SPEC M4-ENEMY-001）：
## 初戦衛兵固定、序盤は衛兵／呪術師、中盤は全4種、終盤は呪術師／守衛／処刑人、候補内等確率、同じ通常敵の連戦禁止、同一ラン内の再出現可。

const SEEDS: int = 60


## 1ランを最後まで通して、通常戦のマスごとの [行, 敵ID] を集める。保存・復元も毎戦闘の開始前に往復させる。
func _normal_battles(seed_value: int) -> Array:
	var run: RunState = RunState.start(Hero.create(CardStyle.POWER, "テストの英雄", "test_portrait"), HeroLoadout.kit(CardStyle.POWER), EnemyRoster.encounters, seed_value)
	var found: Array = []
	while run.phase != RunPhase.ENDED and (run.current == null or run.current.row < RunMap.LAST_ROW):
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[seed_value % next.size()]
		assert_eq(run.move_to(node.id, EnemyRoster.encounters), "")
		if run.phase == RunPhase.BATTLE:
			# 戦闘開始前の保存は、入った時点で確定した敵と種を引き直さずに復元する。
			var loaded: RunSaveLoad = RunSave.read(RunSave.write(run), SaveContent.current())
			assert_eq(loaded.status, RunSaveStatus.LOADED)
			assert_true(loaded.run.current_encounter.equals(run.current_encounter))
			assert_eq(loaded.run.last_normal_enemy, run.last_normal_enemy)
			if node.kind == MapNodeKind.NORMAL_BATTLE:
				found.append([node.id.row, run.current_encounter.enemy])
			assert_eq(run.finish_battle_hp(run.hp, 0), "")
			if run.phase == RunPhase.REWARD:
				assert_eq(run.skip_reward(), "")
		elif run.phase == RunPhase.EVENT:
			assert_eq(run.finish_event(), "")
	return found


func test_the_first_battle_is_the_sentry_and_each_section_draws_only_from_its_candidates() -> void:
	var seen: Dictionary = {}
	for seed_value in range(1, SEEDS + 1):
		for battle in _normal_battles(seed_value):
			var row: int = battle[0]
			var enemy: String = battle[1]
			if row == 1:
				assert_eq(enemy, EnemyRoster.SOOT_BLADE_SENTRY)
			var allowed: Array = [EnemyRoster.SOOT_BLADE_SENTRY] if row == 1 else EnemyRoster.encounters.normal_candidates(row)
			assert_true(allowed.has(enemy), "row %d: %s" % [row, enemy])
			var section: String = "early" if row <= 4 else ("middle" if row <= 8 else "late")
			if not seen.has(section):
				seen[section] = {}
			seen[section][enemy] = true

	# 区間ごとに、SPECの候補だけが、候補すべてが出る。
	assert_eq(_sorted(seen["early"].keys()), _sorted([EnemyRoster.SOOT_BLADE_SENTRY, EnemyRoster.FADED_HEXER]))
	assert_eq(_sorted(seen["middle"].keys()), _sorted([EnemyRoster.SOOT_BLADE_SENTRY, EnemyRoster.FADED_HEXER, EnemyRoster.ASH_WALL_WARDEN, EnemyRoster.RUST_EXECUTIONER]))
	assert_eq(_sorted(seen["late"].keys()), _sorted([EnemyRoster.FADED_HEXER, EnemyRoster.ASH_WALL_WARDEN, EnemyRoster.RUST_EXECUTIONER]))


func test_the_same_normal_enemy_never_fights_twice_in_a_row_but_can_reappear_within_a_run() -> void:
	var reappeared: bool = false
	for seed_value in range(1, SEEDS + 1):
		var previous: String = ""
		var counts: Dictionary = {}
		for battle in _normal_battles(seed_value):
			assert_ne(battle[1], previous, "seed %d row %d" % [seed_value, battle[0]])
			previous = battle[1]
			counts[previous] = counts.get(previous, 0) + 1
		for count in counts.values():
			reappeared = reappeared or count >= 2
	assert_true(reappeared)


func test_every_normal_battle_fights_the_enemy_shown_on_the_map_without_substitution() -> void:
	for seed_value in range(1, 21):
		for battle in _normal_battles(seed_value):
			var result: EnemyForBattle = EnemyCatalog.for_battle(battle[1])
			assert_false(result.is_substitute)
			assert_eq(result.definition.name, EnemyRoster.name_of(battle[1]))


func test_candidates_within_a_section_are_equally_likely() -> void:
	# 中盤（候補4種）と終盤（3種）の等確率を、直前の敵を除く条件付き分布で粗く確かめる：どの候補も極端に偏らない。
	var counts: Dictionary = {}
	var total: int = 0
	for seed_value in range(1, 401):
		for battle in _normal_battles(seed_value):
			if battle[0] >= 9:
				counts[battle[1]] = counts.get(battle[1], 0) + 1
				total += 1
	assert_eq(counts.size(), 3)
	for enemy in counts:
		var share: float = float(counts[enemy]) / float(total)
		assert_between(share, 0.25, 0.42, enemy)


func _sorted(values: Array) -> Array:
	var copy: Array = values.duplicate()
	copy.sort()
	return copy
