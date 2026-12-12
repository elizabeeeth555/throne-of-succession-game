extends GutTest
## 保存データを読むときの照合先（今のゲームの中身の敵の候補・カードの定義・刻印の文）。


func test_it_checks_against_the_current_encounters_cards_and_inscriptions() -> void:
	var content: RunSaveContent = SaveContent.current()

	assert_same(content.encounters, EnemyRoster.encounters)
	for definition in CardCatalog.all():
		assert_true(content.is_known_card.call(definition.id), definition.id)
	assert_false(content.is_known_card.call("unknown_card"))
	for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
		assert_true(content.is_known_inscription.call(HeroLoadout.kit(style).inscription))
	assert_false(content.is_known_inscription.call(Inscription.new("unknown_condition", null, HeroLoadout.STARTER_BARRIER)))


func test_a_run_saved_with_the_current_content_can_be_read_back() -> void:
	var style: int = CardStyle.GUARD
	var run: RunState = RunState.start(Hero.create(style, "テストの英雄", "test_portrait"), HeroLoadout.kit(style), EnemyRoster.encounters, 5)
	var first: Array[MapNode] = run.choices
	assert_eq(run.move_to(first[0].id, EnemyRoster.encounters), "")

	var loaded: RunSaveLoad = RunSave.read(RunSave.write(run), SaveContent.current())

	assert_eq(loaded.status, RunSaveStatus.LOADED)
	assert_true(loaded.run.hero.equals(run.hero))
