extends GutTest
## 刻印工房（M4-INS-002）を実際の刻印カタログで通す：母集団がカタログと一致、交換した刻印が次の戦闘と保存に反映される。

const R = preload("res://test/unit/core/run/run_test_support.gd")


func _at_workshop(seed_value: int = 1) -> RunState:
	var run: RunState = R.start(seed_value)
	while true:
		var next: Array[MapNode] = run.map.next_of(run.current)
		var node: MapNode = next[0]
		for candidate in next:
			if candidate.kind == MapNodeKind.INSCRIPTION_WORKSHOP:
				node = candidate
		R.move_next(run, node.id.lane)
		if node.kind == MapNodeKind.INSCRIPTION_WORKSHOP:
			return run
		R.clear(run)
	return run


func test_the_pool_has_every_condition_and_effect_of_the_catalog() -> void:
	var pool := InscriptionCatalog.workshop_pool()
	var conditions: Array[String] = []
	for tier in InscriptionPool.Tier.size():
		conditions.append_array(pool.conditions_in(tier))
	var effects: Array[String] = []
	for category in InscriptionPool.Category.size():
		effects.append_array(pool.effects_in(category))
	assert_eq(conditions, InscriptionCatalog.condition_ids())
	assert_eq(effects, InscriptionCatalog.effect_ids())
	assert_eq(pool.conditions_in(InscriptionPool.Tier.LOW).size(), 3)
	assert_eq(pool.effects_in(InscriptionPool.Category.BASIC).size(), 4)
	assert_true(pool.needs_color(InscriptionCatalog.ATTUNEMENT))


func test_every_offered_combination_can_be_built_and_described() -> void:
	for seed_value in range(1, 30):
		var run := _at_workshop(seed_value)
		run.begin_inscription_workshop(InscriptionCatalog.workshop_pool())
		for condition in run.inscription_offer.conditions:
			var fresh := _at_workshop(seed_value)
			fresh.begin_inscription_workshop(InscriptionCatalog.workshop_pool())
			assert_eq(fresh.choose_inscription_condition(InscriptionCatalog.workshop_pool(), condition, ManaColor.BLUE if condition == InscriptionCatalog.ATTUNEMENT else null), "")
			for effect in fresh.inscription_offer.effects:
				var inscription := Inscription.new(condition, fresh.inscription_offer.condition_color, effect)
				assert_not_null(InscriptionCatalog.build(inscription), "%s×%s" % [condition, effect])
				assert_ne(InscriptionText.describe(inscription), "")


func test_the_swapped_inscription_reaches_the_next_battle_and_the_save() -> void:
	var run := _at_workshop()
	var pool := InscriptionCatalog.workshop_pool()
	run.begin_inscription_workshop(pool)
	var condition: String = run.inscription_offer.conditions[2]
	assert_eq(run.choose_inscription_condition(pool, condition), "")
	var effect: String = run.inscription_offer.effects[0]
	assert_eq(run.choose_inscription_effect(effect), "")
	var expected := Inscription.new(condition, null, effect)
	assert_true(run.inscription.equals(expected))

	var loaded: RunSaveLoad = RunSave.read(RunSave.write(run), SaveContent.current())
	assert_eq(loaded.status, RunSaveStatus.LOADED, loaded.problem)
	assert_true(loaded.run.inscription.equals(expected))

	while run.phase != RunPhase.BATTLE:
		if run.phase == RunPhase.MAP:
			R.move_next(run)
		else:
			R.clear(run)
	var setup: CombatantSetup = run.create_hero_setup(R.resolve_card, InscriptionCatalog.build)
	assert_true((setup.inscription.source as Inscription).equals(expected))


func test_an_adjusted_attunement_colour_reaches_the_save() -> void:
	var run := _at_workshop()
	var kept := Inscription.new(InscriptionCatalog.ATTUNEMENT, ManaColor.RED, HeroLoadout.STARTER_DAMAGE)
	assert_true(run.inscription.equals(kept))
	var pool := InscriptionCatalog.workshop_pool()
	run.begin_inscription_workshop(pool)
	run.choose_inscription_condition(pool, InscriptionCatalog.ATTUNEMENT, ManaColor.YELLOW)
	run.choose_inscription_effect(run.inscription_offer.effects[0])
	var loaded: RunSaveLoad = RunSave.read(RunSave.write(run), SaveContent.current())
	assert_eq(loaded.status, RunSaveStatus.LOADED, loaded.problem)
	assert_eq(loaded.run.inscription.condition_color, ManaColor.YELLOW)
