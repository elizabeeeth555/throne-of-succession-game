extends GutTest
## 王門の支度場の通し（M4-SHOP-003）：Main の画面遷移で、行商人・泉・編成を繰り返し利用し（商品・購入済み枠・泉の無料1回・価格回数を保持）、王座の間へ進んで王戦に入る。
## Main は自動保存でユーザーの保存データ（user://run.save）を書き換えるので、テストの前後で退避・復元する。

const SAVE_BACKUP: String = "user://run.save.test_backup"

var _had_save: bool = false


func before_each() -> void:
	_had_save = FileAccess.file_exists(RunSaveFile.DEFAULT_PATH)
	if _had_save:
		DirAccess.copy_absolute(RunSaveFile.DEFAULT_PATH, SAVE_BACKUP)
		DirAccess.remove_absolute(RunSaveFile.DEFAULT_PATH)


func after_each() -> void:
	if _had_save:
		DirAccess.copy_absolute(SAVE_BACKUP, RunSaveFile.DEFAULT_PATH)
		DirAccess.remove_absolute(SAVE_BACKUP)
	else:
		DirAccess.remove_absolute(RunSaveFile.DEFAULT_PATH)


func _run_at_gate() -> RunState:
	var hero := Hero.create(CardStyle.POWER, "通しの英雄", "test_portrait")
	var run := RunState.start(hero, HeroLoadout.kit(CardStyle.POWER), EnemyRoster.encounters, 7)
	while run.current == null or run.current.row < RunMap.LAST_ROW:
		var next: Array[MapNode] = run.map.next_of(run.current)
		assert_eq(run.move_to(next[0].id, EnemyRoster.encounters), "")
		if run.current.row < RunMap.LAST_ROW:
			if run.phase == RunPhase.BATTLE:
				run.finish_battle_hp(run.hp, 0)
				if run.phase == RunPhase.REWARD:
					run.skip_reward()
			else:
				run.finish_event()
	return run


func _button(screen: Node, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func _press(main: Main, node_name: String) -> void:
	_button(main._screen, node_name).pressed.emit()
	await wait_process_frames(3)


func test_the_gate_flow_from_the_hall_to_the_king_battle() -> void:
	var run := _run_at_gate()
	run.gold = 500
	run.hp = 10
	var main := (load("res://Main.tscn") as PackedScene).instantiate() as Main
	add_child_autofree(main)
	main._run = run
	main._show_run()
	await wait_process_frames(3)
	assert_true(main._screen is KingsGateScreen)

	# 行商人：初回の入店で商品が確定する。無料リロール（1回目）を使い、商品を1つ買う。
	await _press(main, "MerchantButton")
	assert_true(main._screen is MerchantScreen)
	await _press(main, "RerollButton")
	assert_true(run.shop_free_reroll_used)
	var goods: Array = run.shop_offer.slots.duplicate()
	assert_eq(run.merchant_buy(0), "")
	var after_buy: Array = run.shop_offer.slots.duplicate()
	assert_eq(_button(main._screen, "LeaveButton").text, "王門へ戻る")
	await _press(main, "LeaveButton")
	assert_true(main._screen is KingsGateScreen, "確認なしで王門へ戻る")

	# 泉：最初の利用で無料回復（HP+6）。2回目は無料回復なし、有料回復は王門で共有の価格回数で行う。
	await _press(main, "SpringButton")
	assert_true(main._screen is SpringScreen)
	assert_eq(run.hp, 16)
	await _press(main, "HealButton")
	assert_eq(run.hp, 21)
	assert_eq(run.spring_paid_heals, 1)
	await _press(main, "LeaveButton")
	assert_true(main._screen is KingsGateScreen)
	await _press(main, "SpringButton")
	assert_eq(run.hp, 21, "2回目の入場では無料回復しない")
	assert_true(run.spring_revisited)
	assert_eq(run.next_spring_price(), 30, "有料価格の回数は保持される")
	await _press(main, "LeaveButton")

	# 行商人へ再訪：商品・購入済み枠は保持され、リロール状態も引き継ぐ（無料は使用済み、次は有料10）。
	await _press(main, "MerchantButton")
	assert_eq(run.shop_offer.slots, after_buy)
	assert_true(run.shop_offer.purchased[0])
	assert_ne(goods, [])
	assert_eq(run.next_reroll_price(), 10)
	await _press(main, "LeaveButton")

	# 王座の間へ：キャンセルで広間に残り、確定で王戦に入る。
	assert_true(main._screen is KingsGateScreen)
	await _press(main, "AdvanceButton")
	main._screen.find_child("AdvanceThroneDialog", true, false).find_child("CancelButton", true, false).pressed.emit()
	await wait_process_frames(3)
	assert_true(main._screen is KingsGateScreen)
	await _press(main, "AdvanceButton")
	main._screen.find_child("AdvanceThroneDialog", true, false).find_child("ConfirmButton", true, false).pressed.emit()
	await wait_process_frames(3)

	assert_eq(run.phase, RunPhase.BATTLE)
	assert_eq(run.current.row, RunMap.KING_ROW)
	assert_true(main._screen is BattleScreen)
	assert_false(run.is_kings_gate(), "王戦に入った後は支度場へ戻れない")
	var saved := RunSaveFile.read()
	assert_true(saved.exists, "王戦の開始前が保存地点になる")
