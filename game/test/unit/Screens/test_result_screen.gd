extends GutTest
## ランの結果画面（シーン）。結果ごとの表示・項目の反映・押下の通知が1回だけであること・終わっていないランはnullになること。

var _to_title: int = 0
var _new_run: int = 0


func _ended_run(outcome: int) -> RunState:
	var hero: Hero = HeroSelection.generate(HeroLoadout.looks, 1).candidates[0]
	var run := RunState.start(hero, HeroLoadout.kit(hero.style), EnemyRoster.encounters, 12345)
	run.add_play_time(754 * 10000000)
	if outcome == RunOutcome.RETIRED:
		run.retire()
		return run
	run.move_to(run.choices[0].id, EnemyRoster.encounters)
	if run.phase == RunPhase.BATTLE:
		run.finish_battle_hp(0, 0 if outcome == RunOutcome.MUTUAL_DEFEAT else 5)
	return run


func _make(run: RunState) -> ResultScreen:
	_to_title = 0
	_new_run = 0
	var screen := ResultScreen.create(run, func() -> void: _to_title += 1, func() -> void: _new_run += 1)
	add_child_autofree(screen)
	return screen


func _text(screen: Node, node_name: String) -> String:
	return (screen.find_child(node_name, true, false) as Label).text


func test_unfinished_run_returns_null() -> void:
	var hero: Hero = HeroSelection.generate(HeroLoadout.looks, 1).candidates[0]
	var run := RunState.start(hero, HeroLoadout.kit(hero.style), EnemyRoster.encounters, 1)
	assert_null(ResultScreen.create(run, Callable(), Callable()))
	assert_push_error("ランが終わっていません。")


func test_shows_every_row_from_the_run() -> void:
	var run := _ended_run(RunOutcome.RETIRED)
	var screen := _make(run)
	assert_eq(_text(screen, "OutcomeLabel"), GameText.outcome(RunOutcome.RETIRED))
	assert_eq(_text(screen, "OutcomeValueLabel"), GameText.outcome(RunOutcome.RETIRED))
	assert_eq(_text(screen, "HeroValueLabel"), "%s（%s）" % [run.hero.name, GameText.style(run.hero.style)])
	assert_eq(_text(screen, "HpValueLabel"), "%d / %d" % [run.hp, RunState.MAX_HP])
	assert_eq(_text(screen, "DefeatedValueLabel"), "%d" % run.defeated)
	assert_eq(_text(screen, "PlayTimeValueLabel"), GameText.play_time(run.play_time_ticks))
	assert_eq(_text(screen, "ReserveValueLabel"), "なし")
	assert_eq(_text(screen, "BagValueLabel"), "赤3・青3・黄3")
	assert_string_contains(_text(screen, "DeckValueLabel"), "基本攻撃")
	assert_ne(_text(screen, "InscriptionValueLabel"), "")


func test_outcome_color_variation_follows_outcome() -> void:
	var expected := {
		RunOutcome.RETIRED: &"ResultOutcomeRetiredLabel",
		RunOutcome.MUTUAL_DEFEAT: &"ResultOutcomeDefeatLabel",
		RunOutcome.DEFEAT: &"ResultOutcomeDefeatLabel",
	}
	for outcome in expected:
		var run := _ended_run(outcome)
		if run.outcome != outcome:
			continue
		var screen := _make(run)
		assert_eq((screen.find_child("OutcomeLabel", true, false) as Label).theme_type_variation, expected[outcome])


func test_buttons_notify_once_in_total() -> void:
	var screen := _make(_ended_run(RunOutcome.RETIRED))
	var to_title := screen.find_child("ToTitleButton", true, false) as Button
	var new_run := screen.find_child("NewRunButton", true, false) as Button
	to_title.pressed.emit()
	new_run.pressed.emit()
	to_title.pressed.emit()
	assert_eq(_to_title, 1)
	assert_eq(_new_run, 0)
	assert_true(to_title.disabled)
	assert_true(new_run.disabled)
