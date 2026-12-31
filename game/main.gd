class_name Main
extends Control
## 起動時の画面。タイトル・英雄選択・マップ・戦闘・結果の画面を切り替える。ランの状態を1つ持ち、操作をランへ伝えてから、ランの段階に合う画面を出す。
## 英雄の候補の抽選とランの乱数の種はここで作って渡し（乱数は core の外から渡す方針）、戦闘の種はマスに入った時点でランが確定したものを使う。
##
## プレイ時間（M4-RUN-003）は、ランの開始（英雄選択の確定）から結果画面を出すまでの実時間を、画面（マップ・戦闘）を区別せずに数える。
## ランへの操作を伝える直前と保存の直前に、前回から経った時間をランへ加える（RunState.add_play_time）ので、ランを終える操作の直前までが含まれる。
## 中断してから再開するまで（タイトルに戻っている間）は数えない。
##
## 自動保存（M4-RUN-004）：ランの段階が変わって画面を出し直すたびに、core の決まり（RunSave.action_for）に従って保存データを上書き・維持・削除する。
## 中断はランを手放してタイトルへ戻るだけで、再開は最後の保存地点から行う（タイトルの「続きから」）。

## 時間の単位の換算：1マイクロ秒は、ランのプレイ時間の刻み（100ナノ秒）の10個分。
const _TICKS_PER_USEC: int = 10

var _screen: Control = null
var _run: RunState = null
## 前回ランへプレイ時間を加えた時点（Time.get_ticks_usec）。計測を止めている間は負の値。
var _play_clock_start_usec: int = -1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var background := ColorRect.new()
	background.color = Palette.BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_show_title()


## タイトルを出す（M4-RUN-001）。出すたびに保存データを読み直し、「続きから」の有効／無効を決める。
func _show_title() -> void:
	_show(TitleScreen.create(_defer.bind(_show_hero_select), _load_continue_option(), _defer.bind(_show_simulation_setup)))


## 戦闘シミュレーション（M4-SIM-001）の方式（回数制／循環制の手札3枚・5枚）を選ばせる。
func _show_simulation_setup() -> void:
	_show(SimulationSetupScreen.create(
		func(hand_size: int) -> void: _defer(_start_simulation.bind(hand_size)),
		_defer.bind(_show_title),
		func(style: int) -> void: _defer(_start_pool_simulation.bind(style))))


## 戦闘シミュレーション（M4-SIM-001）を始める。ランは作らず（_run は null のまま）、保存データにも触れない。
## 戦闘ごとに新しい乱数の種を使う（再戦も同じ）。再戦は同じ方式（circulation_hand_size：回数制は0）で始める。
func _start_simulation(circulation_hand_size: int) -> void:
	_run = null
	_play_clock_start_usec = -1
	var screen := BattleScreen.create_simulation(_new_seed(), _defer.bind(_start_simulation.bind(circulation_hand_size)), _defer.bind(_show_title), circulation_hand_size)
	if screen == null:
		push_error("戦闘シミュレーションを始められません。タイトルへ戻ります。")
		_show_title()
		return
	_show(screen)


## 3流派プール検証（M4-SIM-002）を始める。ランは作らず（_run は null のまま）、保存データにも触れない。
## 戦闘ごとに新しい乱数の種（＝新しいデッキ）を使う。再戦は同じ流派（style）で作り直す。
func _start_pool_simulation(style: int) -> void:
	_run = null
	_play_clock_start_usec = -1
	var screen := BattleScreen.create_pool_simulation(_new_seed(), style, _defer.bind(_start_pool_simulation.bind(style)), _defer.bind(_show_title))
	if screen == null:
		push_error("3流派プール検証を始められません。タイトルへ戻ります。")
		_show_title()
		return
	_show(screen)


## 英雄選択を出す（M4-RUN-001）。候補はここで一度だけ抽選し、選択を変えても引き直さない。
## 保存データはここでは消さず、ランを始めたときの自動保存で上書きする。
func _show_hero_select() -> void:
	var selection := HeroSelection.generate(HeroLoadout.looks, _new_seed())
	_show(HeroSelectScreen.create(selection, func(hero: Hero) -> void: _defer(_start_run.bind(hero))))


## 保存データを読み、「続きから」の表示を作る。保存データがなければ null。読めない・壊れている・版が違う保存データは、理由を出して押せない「続きから」にする
## （新しいランに置き換えたり、止めたりしない。保存データは新しいランを始めたときに上書きされる）。
func _load_continue_option() -> TitleScreen.ContinueOption:
	var file := RunSaveFile.read()
	if not file.error.is_empty():
		push_error(file.error)
		return TitleScreen.ContinueOption.new("保存データを読み込めないため、続きから再開できません")
	if not file.exists:
		return null

	var result := RunSave.read(file.text, SaveContent.current())
	if result.run != null:
		return TitleScreen.ContinueOption.new(_summary(result.run), _defer.bind(_resume_run.bind(result.run)))

	push_warning("保存データから再開できません（%d）：%s" % [result.status, result.problem])
	var note: String = "保存データの版が違うため、続きから再開できません" if result.status == RunSaveStatus.VERSION_MISMATCH \
		else "保存データが壊れているため、続きから再開できません"
	return TitleScreen.ContinueOption.new(note)


## 「続きから」の下に出す、中断したランの概要。
static func _summary(run: RunState) -> String:
	var progress: String = "出発前"
	if run.current != null:
		var row: int = run.current.row
		progress = GameText.row(row) if row > RunMap.LAST_ROW else "%s / %d" % [GameText.row(row), RunMap.LAST_ROW]
	return "中断したラン：%s（%s）　進行 %s　HP %d / %d" % [run.hero.name, GameText.style(run.hero.style), progress, run.hp, RunState.MAX_HP]


## 選んだ英雄とその流派の初期構成でランを始め、マップを出す（M4-RUN-001。選択確定後は追加確認なしでマップへ）。
## 英雄の名前・容姿はランの状態に入り、ラン開始直後の自動保存から保存される。
func _start_run(hero: Hero) -> void:
	_run = RunState.start(hero, HeroLoadout.kit(hero.style), EnemyRoster.encounters, _new_seed())
	_restart_play_clock()
	_show_run()


## 保存地点から再開する（M4-RUN-004）。戻したランの段階に合う画面をそのまま出す（戦闘開始前なら戦闘画面へ直接入る。#50）。
func _resume_run(run: RunState) -> void:
	_run = run
	_restart_play_clock()
	_show_run()


## ランの段階に合う画面を出す：終わっていれば結果画面、戦闘の開始待ちなら戦闘画面（開始の案内は挟まない。#50）、
## それ以外はマップ（戦闘以外のマスではイベント画面が重なる）。出す前に保存データを今の段階に合わせる（戦闘開始前の保存もここで行う）。
func _show_run() -> void:
	_update_save()
	match _run.phase:
		RunPhase.ENDED:
			_show_result()
			return
		RunPhase.BATTLE:
			_start_battle()
			return
		RunPhase.REWARD:
			_show_reward()
			return
		RunPhase.EVENT:
			if _run.is_card_event():
				_show_card_event()
				return
			if _run.is_mana_workshop():
				_show_mana_workshop()
				return
			if _run.is_inscription_workshop():
				_show_inscription_workshop()
				return
			if _run.is_merchant():
				_show_merchant()
				return
			if _run.is_spring():
				_show_spring()
				return
			if _run.is_gate_hall():
				_show_kings_gate()
				return

	_show(MapScreen.create(
		_run,
		func(id: MapNodeId) -> void: _defer(_enter.bind(id)),
		_defer.bind(_pass_event),
		_defer.bind(_suspend),
		_defer.bind(_retire),
		_swap_cards))


## 保存データを今の段階に合わせる（保存地点なら上書き、イベント中は維持、ランが終わったら削除）。保存の直前に、まだ加えていないプレイ時間を加える。
## 書き込めなくてもゲームは続ける（前の保存データは原子的な書き込みで壊れずに残る）。
func _update_save() -> void:
	_count_play_time()
	var error: String = ""
	match RunSave.action_for(_run):
		RunSaveAction.WRITE:
			error = RunSaveFile.write(RunSave.write(_run))
		RunSaveAction.DELETE:
			error = RunSaveFile.delete()
	if not error.is_empty():
		push_error("保存データを更新できません：%s" % error)


## 編成で2枚のカードの位置を入れ替える（M4-DECK-001）。成立したらすぐ保存する（保存ボタンはない）。画面は出し直さず、編成モーダルとマップが自分で表示を更新する。
## 失敗の理由（成功なら空文字）を返す。
func _swap_cards(first_id: int, second_id: int) -> String:
	_count_play_time()
	var error: String = _run.swap_cards(first_id, second_id)
	if error.is_empty():
		_update_save()
	return error


## 中断してタイトルへ（M4-RUN-004）。ランを手放し、プレイ時間の計測を止める。再開は最後の保存地点から。
func _suspend() -> void:
	_play_clock_start_usec = -1
	_run = null
	_show_title()


func _enter(id: MapNodeId) -> void:
	_count_play_time()
	_report(_run.move_to(id, EnemyRoster.encounters))
	_show_run()


## 今のマスの戦闘を、ランの今のHP・デッキ・恒久袋と、マスに入った時点で確定した敵と種で始める（M4-RUN-002）。
func _start_battle() -> void:
	var encounter := _run.current_encounter
	var enemy := EnemyCatalog.for_battle(encounter.enemy).definition
	var hero_setup := _run.create_hero_setup(CardCatalog.get_definition, InscriptionCatalog.build)
	var screen: BattleScreen = null
	if hero_setup != null:
		screen = BattleScreen.create(
			hero_setup,
			RunState.MAX_HP,
			_run.hero.style,
			enemy,
			encounter.seed_value,
			func(battle: Battle) -> void: _defer(_finish_battle.bind(battle)),
			_defer.bind(_retire),
			_defer.bind(_suspend))
	if screen == null:
		# 戦闘を始められないランは続けられないので、保存地点（戦闘開始前）を残したままタイトルへ戻る。
		push_error("戦闘を始められません。タイトルへ戻ります。")
		_suspend()
		return
	_show(screen)


## 決着した戦闘をランへ反映する。通常戦・エリート戦の勝利は報酬画面へ（通貨を受け取り、カード候補から獲得か見送りの後にマップへ戻る）、
## 王戦の決着や英雄の敗北でランが終わったら結果画面を出す（M4-REWARD-001）。
func _finish_battle(battle: Battle) -> void:
	_count_play_time()
	_report(_run.finish_battle(battle, RewardCatalog.pool()))
	_show_run()


## 勝利報酬の画面を出す（M4-REWARD-001）。報酬選択中は保存しない（中断すると戦闘の開始前から再開する）。
func _show_reward() -> void:
	_show(RewardScreen.create(
		_run,
		func(index: int, replace_card_id: int) -> void: _defer(_claim_reward.bind(index, replace_card_id)),
		_defer.bind(_skip_reward),
		_defer.bind(_suspend),
		_defer.bind(_retire)))


## カード獲得イベントの画面を出す（M4-REWARD-001）。流派を選ぶと候補が確定し、画面は候補つきで出し直す。
func _show_card_event() -> void:
	_show(CardEventScreen.create(
		_run,
		func(style: int) -> void: _defer(_choose_event_style.bind(style)),
		func(index: int, replace_card_id: int) -> void: _defer(_claim_reward.bind(index, replace_card_id)),
		_defer.bind(_skip_reward),
		_defer.bind(_suspend),
		_defer.bind(_retire)))


## マナ工房の画面を出す（M4-MANA-001）。改造の確定後にランへ反映してマップへ戻る（恒久袋の変更は次の戦闘から）。
func _show_mana_workshop() -> void:
	_show(ManaWorkshopScreen.create(
		_run,
		func(color: int) -> void: _defer(_workshop_add.bind(color)),
		func(mana_id: int, enhancement: int) -> void: _defer(_workshop_enhance.bind(mana_id, enhancement)),
		_defer.bind(_suspend),
		_defer.bind(_retire)))


## 刻印工房の画面を出す（M4-INS-002）。条件の候補はここで確定し（確定済みなら引き直さない）、条件の確定後は効果候補つきで画面を出し直す。
## 効果の確定で刻印を作り替えてマップへ戻る（次の戦闘から反映。保存はマップへ戻った時点で行う）。
func _show_inscription_workshop() -> void:
	_report(_run.begin_inscription_workshop(InscriptionCatalog.workshop_pool()))
	_show(InscriptionWorkshopScreen.create(
		_run,
		func(condition: String, color: Variant) -> void: _defer(_inscription_condition.bind(condition, color)),
		func(effect: String) -> void: _defer(_inscription_effect.bind(effect)),
		_defer.bind(_suspend),
		_defer.bind(_retire)))


## 行商人の画面を出す（M4-SHOP-001）。商品はここで確定し（確定済みなら引き直さない）、購入・強化・リロール・補充は店内に残って画面が自分で表示を更新する。
## 退店の確認が済んだら、戦闘以外のマスと同じくマップへ戻る（店内は保存しない。リロールの回数はマップへ戻った時点の保存で残る）。
func _show_merchant() -> void:
	_report(_run.begin_merchant(RewardCatalog.pool()))
	_show(MerchantScreen.create(
		_run,
		func(slot: int, replace_card_id: int) -> String: return _merchant_op(_run.merchant_buy.bind(slot, replace_card_id)),
		func(card_id: int) -> String: return _merchant_op(_run.merchant_upgrade.bind(card_id, RewardCatalog.pool())),
		func() -> String: return _merchant_op(_run.merchant_reroll.bind(RewardCatalog.pool())),
		func() -> String: return _merchant_op(_run.merchant_refill.bind(RewardCatalog.pool())),
		_defer.bind(_leave_facility),
		_defer.bind(_suspend),
		_defer.bind(_retire)))


## 治癒の泉の画面を出す（M4-SHOP-002）。入場時の無料回復はここで一度だけ行い（入場済みなら繰り返さない）、有料回復は泉に残って画面が自分で表示を更新する。
## 退場の確認が済んだら、戦闘以外のマスと同じくマップへ戻る（泉の中は保存しない。有料回復の回数・HP・所持金はマップへ戻った時点の保存で残る）。
func _show_spring() -> void:
	_report(_run.begin_spring())
	_show(SpringScreen.create(
		_run,
		func() -> String:
			_count_play_time()
			return _run.spring_heal(),
		_defer.bind(_leave_facility),
		_defer.bind(_suspend),
		_defer.bind(_retire)))


## 王門の支度場の広間を出す（M4-SHOP-003）。行商人・泉は既存の画面へ移り（各画面から広間へ戻るのに確認はない）、編成は広間の編成モーダルで行う。
## 「王座の間へ進む」の確認が済んだら王戦の開始待ちへ入る（以後支度場へは戻れない）。王門の中は保存しない（保存は王戦に入った時点から）。
func _show_kings_gate() -> void:
	_show(KingsGateScreen.create(
		_run,
		func(facility: int) -> void: _defer(_enter_facility.bind(facility)),
		_defer.bind(_advance_to_throne),
		_swap_cards,
		_defer.bind(_suspend),
		_defer.bind(_retire)))


func _enter_facility(facility: int) -> void:
	_count_play_time()
	_report(_run.enter_gate_facility(facility))
	_show_run()


## 行商人・泉から出る。王門の中なら確認なしで王門の広間へ、それ以外はマップへ戻る（戦闘以外のマスと同じ）。
func _leave_facility() -> void:
	if _run.is_kings_gate():
		_count_play_time()
		_report(_run.leave_gate_facility())
		_show_run()
		return
	_pass_event()


func _advance_to_throne() -> void:
	_count_play_time()
	_report(_run.advance_to_throne(EnemyRoster.encounters))
	_show_run()


## 行商人の店内の操作をランへ伝える（画面は出し直さない）。失敗の理由（成功なら空文字）を返す。
func _merchant_op(operation: Callable) -> String:
	_count_play_time()
	return operation.call()


func _inscription_condition(condition: String, color: Variant) -> void:
	_count_play_time()
	_report(_run.choose_inscription_condition(InscriptionCatalog.workshop_pool(), condition, color))
	_show_run()


func _inscription_effect(effect: String) -> void:
	_count_play_time()
	_report(_run.choose_inscription_effect(effect))
	_show_run()


func _workshop_add(color: int) -> void:
	_count_play_time()
	_report(_run.workshop_add_mana(color))
	_show_run()


func _workshop_enhance(mana_id: int, enhancement: int) -> void:
	_count_play_time()
	_report(_run.workshop_enhance_mana(mana_id, enhancement))
	_show_run()


func _choose_event_style(style: int) -> void:
	_count_play_time()
	_report(_run.choose_event_style(style, RewardCatalog.pool()))
	_show_run()


## 提示中の候補から獲得してマップへ戻る（上限のときは replace_card_id の既存カードと交換）。
func _claim_reward(index: int, replace_card_id: int) -> void:
	_count_play_time()
	_report(_run.claim_reward(index, replace_card_id))
	_show_run()


## 候補を獲得せずにマップへ戻る。
func _skip_reward() -> void:
	_count_play_time()
	_report(_run.skip_reward())
	_show_run()


## 戦闘以外のマスを通過してマップへ戻る（王門の支度場も同じ。通過後は王戦のマスを他のマスと同じく選んで入る）。
func _pass_event() -> void:
	_count_play_time()
	_report(_run.finish_event())
	_show_run()


func _retire() -> void:
	_count_play_time()
	_report(_run.retire())
	_show_run()


## ランへの操作が受け付けられなかった理由を残す。画面は状態から出し直すので、続けて今の段階の画面を出す。
static func _report(error: String) -> void:
	if not error.is_empty():
		push_error("ランへの操作を受け付けられませんでした：%s" % error)


## 結果画面を出す（M4-RUN-003）。「タイトルへ戻る」はタイトルへ、「新しいランを始める」は新しい候補の英雄選択へ、どちらも追加確認なしで遷移する
## （ランが終わった時点で保存データは削除済みなので、破棄の確認は要らない）。
func _show_result() -> void:
	_play_clock_start_usec = -1
	_show(ResultScreen.create(
		_run,
		_defer.bind(_leave_run.bind(_show_title)),
		_defer.bind(_leave_run.bind(_show_hero_select))))


func _leave_run(next: Callable) -> void:
	_run = null
	next.call()


## 前回加えてから経った時間をランのプレイ時間へ加える。ランへの操作を伝える直前に呼ぶ。
func _count_play_time() -> void:
	if _run.phase != RunPhase.ENDED:
		_report(_run.add_play_time(_elapsed_ticks()))

	_restart_play_clock()


func _restart_play_clock() -> void:
	_play_clock_start_usec = Time.get_ticks_usec()


func _elapsed_ticks() -> int:
	if _play_clock_start_usec < 0:
		return 0
	return (Time.get_ticks_usec() - _play_clock_start_usec) * _TICKS_PER_USEC


## 画面の切り替えは、押されたボタンの処理が終わってから行う（押されたボタンを含む画面を、その処理中に解放しない）。
static func _defer(action: Callable) -> void:
	action.call_deferred()


## ランごと・英雄選択ごとに変える乱数の種（1以上、符号付き64ビットの最大値未満）。
func _new_seed() -> int:
	var value: int = ((_rng.randi() << 32) | _rng.randi()) & 0x7FFFFFFFFFFFFFFF
	return value if value != 0 else 1


func _show(screen: Control) -> void:
	if _screen != null:
		remove_child(_screen)
		_screen.queue_free()

	_screen = screen
	add_child(screen)
