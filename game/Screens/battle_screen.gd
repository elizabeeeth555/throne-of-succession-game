class_name BattleScreen
extends Control
## 英雄と敵1体の戦闘画面（M4-UI-001 の一部）。戦闘の進め役（BattleSession）を1つ持ち、操作のたびに表示を状態から描き直す。
## ルールの判断（使えるか・どの支払いが合法か・保存できるか・敵が何をするか）は core に聞き、ここでは表示と入力だけを扱う。
## 配置は承認済みモック（戦闘）の 1366×768 の座標に合わせ、刻印は出さない。

## 敵の行動1つごとの間合い（秒）。敵の行動を1つずつ見せるため。
const ENEMY_STEP_SECONDS: float = 0.7

const _ENEMY_CARD_ROW_TOP: float = 104.0
const _ENEMY_MANA_PANEL_HEIGHT: float = 218.0

var _session: BattleSession = null
var _enemy: EnemyDefinition = null
var _style: int = CardStyle.POWER
var _hero_max_hp: int = 0
var _board: Control = null
var _sound: SoundPlayer = null
var _enemy_timer: Timer = null
var _modal: Modal = null
var _log_dialog: LogDialog = null
var _dev_panel: DevPanel = null
var _finished: Callable = Callable()
var _abandon: Callable = Callable()
var _suspend: Callable = Callable()
var _battle_end_notified: bool = false
var _left: bool = false
var _render_queued: bool = false
var _enemy_running: bool = false
var _enemy_error: String = ""


## hero は英雄の戦闘開始時の条件（ランの今のHP・デッキ・恒久袋から作ったもの）、hero_max_hp は英雄の最大HP（HPのバーの表示に使う）、
## style は英雄の流派、enemy は戦う敵、seed_value は戦闘の乱数の種。
## finished は決着の表示から先へ進むときに、決着した戦闘（Battle）で呼ぶ。
## abandon はランをやめる（リタイア）と決めたときに呼ぶ：ラン中メニューのリタイア、または敵の進行でエラーが出て戦闘を続けられないときの「ランをやめる」。
## suspend はラン中メニューで中断を確定したときに呼ぶ（戦闘の途中は保存しないので、再開は戦闘開始前から）。
## 戦闘を始められない条件なら、エラーにして null を返す。
static func create(
		hero: CombatantSetup,
		hero_max_hp: int,
		style: int,
		enemy: EnemyDefinition,
		seed_value: int,
		finished: Callable,
		abandon: Callable,
		suspend: Callable) -> BattleScreen:
	var session := BattleSession.create(hero, enemy.setup, enemy.strategy, seed_value)
	if session == null:
		return null

	var screen := BattleScreen.new()
	screen._session = session
	screen._enemy = enemy
	screen._style = style
	screen._hero_max_hp = hero_max_hp
	screen._finished = finished
	screen._abandon = abandon
	screen._suspend = suspend
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen._board = Control.new()
	screen._board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen._board.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(screen._board)
	screen._sound = SoundPlayer.new()
	screen.add_child(screen._sound)
	# 敵の行動は間合いを取りながら1つずつ進める。画面が解放されれば、タイマーも一緒に止まる。
	screen._enemy_timer = Timer.new()
	screen._enemy_timer.wait_time = ENEMY_STEP_SECONDS
	screen._enemy_timer.one_shot = false
	screen._enemy_timer.timeout.connect(screen._on_enemy_timer_timeout)
	screen.add_child(screen._enemy_timer)
	# 開発用パネルは開発ビルド（エディタからの実行・デバッグ書き出し）でだけ作る。
	if OS.is_debug_build():
		screen._dev_panel = DevPanel.create()
		screen.add_child(screen._dev_panel)

	screen._render()
	return screen


func _ready() -> void:
	_sound.play_bgm(AssetIds.BATTLE_BGM)


func _unhandled_input(event: InputEvent) -> void:
	if _dev_panel != null and event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_F3:
			_dev_panel.visible = not _dev_panel.visible
			get_viewport().set_input_as_handled()


func _battle() -> Battle:
	return _session.battle


## 英雄の操作（カード・ターン終了）を受け付けるか。画面の上に別の画面が開いている間・敵ターンの進行中・敵の進行のエラー後・決着後・英雄の手番でない間は受け付けない。
## 進め役の側でも手番と合法性を確かめるので、ここをすり抜けた二重の入力も二重には解決されない。
func _accepts_hero_input() -> bool:
	return _modal == null and _log_dialog == null and not _enemy_running and _enemy_error.is_empty() \
		and not _battle().is_over() and _battle().active_side == Side.HERO


## 描き直しを次のフレームの頭に1回だけ行う（押されたボタンを、その処理中に解放しない）。
func _queue_render() -> void:
	if _render_queued:
		return

	_render_queued = true
	_render_now.call_deferred()


func _render_now() -> void:
	_render_queued = false
	_render()


func _render() -> void:
	Widgets.clear_children(_board)
	_render_header()
	_render_enemy()
	_render_enemy_mana()
	_render_mana_tray()
	_render_bag()
	_render_hero()
	_render_hand()
	_render_end_turn()
	_render_log_button()
	_render_menu_button()
	_render_enemy_error()
	_render_result()
	if _dev_panel != null:
		_dev_panel.refresh(_session, _side_name)


func _render_header() -> void:
	var header := Widgets.column(2)
	Widgets.place(header, 24, 14, 260, 80)
	header.add_child(Widgets.label("THRONE OF SUCCESSION", 10, Palette.GOLD))
	header.add_child(Widgets.label("ターン %d" % _session.turn, 25))
	header.add_child(Widgets.label("乱数の種 %d" % _session.seed_value, 11, Palette.MUTED))
	_board.add_child(header)

	var text: String
	var color: Color
	var battle := _battle()
	if battle.winner == Side.HERO:
		text = "勝利"
		color = Palette.GOLD
	elif battle.winner == Side.ENEMY:
		text = "敗北"
		color = Palette.ERROR
	elif battle.active_side == Side.HERO:
		text = "あなたの手番"
		color = Palette.BARRIER_TEXT
	else:
		text = "敵の手番"
		color = Palette.ENEMY_HP
	var indicator := Widgets.panel(Widgets.box(Palette.PANEL_BG, Palette.PANEL_BORDER))
	Widgets.place(indicator, 1221, 496, 121, 30)
	var label := Widgets.label(text, 13, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	indicator.add_child(label)
	_board.add_child(indicator)


func _render_enemy() -> void:
	var enemy := _battle().enemy
	var top := Widgets.column(2)
	Widgets.place(top, 323, 18, 720, 80)
	var title := Widgets.row(10)
	var enemy_name := Widgets.label(_enemy.name, 21)
	enemy_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(enemy_name)
	title.add_child(Widgets.label("HP %d / %d" % [enemy.hp, _enemy.setup.hp], 15))
	top.add_child(title)
	top.add_child(Widgets.bar(enemy.hp, _enemy.setup.hp, Palette.ENEMY_HP, 720))
	var barrier := Widgets.label("バリア %d" % enemy.barrier, 14, Palette.BARRIER_TEXT)
	barrier.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_barrier_and_effects(Side.ENEMY, barrier))
	_board.add_child(top)

	# 使えるもの（コストの玉＋名前と効果の文）。モックの公開行動の並びに合わせ、中央に寄せる。
	# 王の手札のカードは名前を添え、敵の手番の間は使用済みを暗くする（固有行動は何度でも使えるので暗くならない。
	# 英雄の手番の間、敵の使用済みは前の敵ターンのものなので出さない）。
	const width: float = 164.0
	const gap: float = 10.0
	var playables := enemy.playables
	var left: float = 683 - (playables.size() * width + (playables.size() - 1) * gap) / 2
	for i in playables.size():
		var playable := playables[i]
		var box := Widgets.panel(Widgets.box(Palette.PANEL_BG, Palette.PANEL_BORDER, 1, 5, 8))
		Widgets.place(box, left + i * (width + gap), 104, width, 56)
		if _battle().active_side == Side.ENEMY and enemy.is_used(playable.key):
			box.modulate = Color(1, 1, 1, 0.4)

		var line := Widgets.row(6)
		var text := Widgets.column(0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if playable is CardInstance:
			var card := playable as CardInstance
			text.add_child(Widgets.label(card.name, 13))
			text.add_child(Widgets.wrapped_label(PlayableText.describe(card), 10, Palette.MUTED))
		else:
			text.add_child(Widgets.label(PlayableText.describe(playable), 13))

		line.add_child(text)
		for slot in playable.cost:
			var orb := ManaOrb.for_slot(slot, 15)
			orb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(orb)

		box.add_child(line)
		_board.add_child(box)

	_render_enemy_traits()

	var portrait := ArtView.create(AssetIds.portrait(_enemy.id), "%s\n（立ち絵）" % _enemy.name)
	Widgets.place(portrait, 566, 168, 234, 296)
	_board.add_child(portrait)


## 敵の特性（王の号令など）と、その今の状態。状態は敵の手番の間だけ出す（英雄の手番の間、敵の履歴は前の敵ターンのもの）。
func _render_enemy_traits() -> void:
	var enemy := _battle().enemy
	if enemy.traits.is_empty():
		return

	var panel := Widgets.panel(Widgets.box(Color("#121a24c4"), Color("#7b6c48"), 1, 7, 10))
	Widgets.place(panel, 323, 172, 230, 96)
	var column := Widgets.column(3)
	for trait_instance in enemy.traits:
		column.add_child(Widgets.label("特性「%s」" % TraitText.name_of(trait_instance), 13, Palette.GOLD))
		column.add_child(Widgets.wrapped_label(TraitText.describe(trait_instance), 11))
		if not _battle().is_over() and _battle().active_side == Side.ENEMY:
			var state: Variant = TraitText.state_of(trait_instance, enemy)
			if state != null:
				column.add_child(Widgets.label("状態：%s" % state, 11, Palette.BARRIER_TEXT))

	panel.add_child(column)
	_board.add_child(panel)


## 右側の敵マナ欄（当ターン・持越・抽選順）。上辺は敵の公開カード行（y=104）にそろえる。
func _render_enemy_mana() -> void:
	var panel := EnemyManaPanel.create(_session)
	Widgets.place(panel, 1124, _ENEMY_CARD_ROW_TOP, 218, _ENEMY_MANA_PANEL_HEIGHT)
	_board.add_child(panel)


## HPバーの下の行：左に待機効果のチップ、右にバリア。
func _barrier_and_effects(side: int, barrier: Label) -> Control:
	var line := Widgets.row(8)
	line.add_child(PendingEffectChips.create(_battle().get_combatant(side).pending_effects))
	line.add_child(barrier)
	return line


## 使えるマナ（持ち越し分は角型枠）とプール。英雄の手番でなければ、使えるマナは空。
func _render_mana_tray() -> void:
	var hero := _battle().hero
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Widgets.place(center, 0, 472, 1366, 62)
	var tray := Widgets.panel(Widgets.box(Color("#1b2634ee"), Color("#7b6c48"), 1, 8, 6))
	var line := Widgets.row(16)

	var available := Widgets.column(3)
	available.add_child(Widgets.label("使えるマナ", 11, Palette.MUTED))
	var orbs := Widgets.row(5)
	for mana in hero.available_mana:
		orbs.add_child(ManaOrb.for_mana(mana, 28))

	if hero.available_mana.is_empty():
		orbs.add_child(Widgets.label("—", 14, Palette.MUTED))

	available.add_child(orbs)
	line.add_child(available)
	line.add_child(VSeparator.new())

	# プールは自ターンを終えるときに保存したマナ。次の自ターン開始で持ち越し分として使えるマナに移る。
	var pool := Widgets.column(3)
	pool.add_child(Widgets.label("プール", 11, Palette.MUTED))
	var slots := Widgets.row(5)
	for mana in hero.pool:
		slots.add_child(ManaOrb.for_mana(mana.with_carried(true), 23))

	for i in range(hero.pool.size(), hero.max_pool_size):
		slots.add_child(ManaOrb.empty_slot(23, true))

	pool.add_child(slots)
	line.add_child(pool)

	tray.add_child(line)
	center.add_child(tray)
	_board.add_child(center)


## 英雄の袋：色ごとの残数（引き済みは中抜き）と合計。将来の順は出さない（M4-BAT-002）。
func _render_bag() -> void:
	var bag := _battle().hero.bag
	var panel := Widgets.panel(Widgets.box(Color("#101823b8"), Color("#3a4558"), 1, 8, 8))
	Widgets.place(panel, 24, 472, 200, 124)
	var column := Widgets.column(6)
	var header := Widgets.row()
	var title := Widgets.label("袋", 11, Palette.MUTED)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(Widgets.label("%d / %d" % [bag.remaining_count(), bag.refill_composition.size()], 13, Palette.MUTED))
	column.add_child(header)

	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		var total: int = bag.refill_composition.count(color)
		var remaining: int = bag.count_of(color)
		var line := Widgets.row()
		var orbs := Widgets.row(5)
		orbs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in total:
			orbs.add_child(ManaOrb.for_bag(color, 20, i >= remaining))

		line.add_child(orbs)
		line.add_child(Widgets.label(str(remaining), 13, Palette.MUTED))
		column.add_child(line)

	panel.add_child(column)
	_board.add_child(panel)


func _render_hero() -> void:
	var hero := _battle().hero
	var line := Widgets.row(9)
	Widgets.place(line, 24, 636, 260, 70)
	var avatar := ArtView.placeholder("肖像")
	avatar.custom_minimum_size = Vector2(42, 42)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(avatar)

	var info := Widgets.column(3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Widgets.row()
	var hero_name := Widgets.label("英雄（%s）" % GameText.style(_style), 14)
	hero_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(hero_name)
	title.add_child(Widgets.label("HP %d / %d" % [hero.hp, _hero_max_hp], 12, Palette.MUTED))
	info.add_child(title)
	info.add_child(Widgets.bar(hero.hp, _hero_max_hp, Palette.HERO_HP, 200))
	info.add_child(_barrier_and_effects(Side.HERO, Widgets.label("バリア %d" % hero.barrier, 13, Palette.BARRIER_TEXT)))
	line.add_child(info)
	_board.add_child(line)


func _render_hand() -> void:
	var hero := _battle().hero
	for i in hero.playables.size():
		var card := hero.playables[i] as CardInstance
		# 使えるかは合法な支払いがあるか（使用済み・同名の待機効果・マナの不足は core が判定する）。
		var playable: bool = _accepts_hero_input() and not PaymentOptions.options_for(_battle(), card.key).is_empty()
		var view := CardView.create(card, hero.is_used(card.key), playable)
		Widgets.place(view, 362 + i * 134, 542, 126, 189)
		view.pressed.connect(_open_play_dialog.bind(card))
		_board.add_child(view)


func _render_end_turn() -> void:
	var button := Widgets.button("ターン終了 →", true, 16)
	Widgets.place(button, 1142, 683, 200, 49)
	button.disabled = not _accepts_hero_input()
	button.pressed.connect(_on_end_turn_pressed)
	_board.add_child(button)


func _open_play_dialog(card: CardInstance) -> void:
	if not _accepts_hero_input():
		return

	var options := PaymentOptions.options_for(_battle(), card.key)
	if options.is_empty():
		return

	var selection := PaymentSelection.create(card.key, options)
	if selection == null:
		return
	_open_modal(PlayDialog.create(card, selection, _play_hero, _close_modal))


func _play_hero(request: PlayRequest) -> void:
	_close_modal()
	if _session.try_play_hero(request):
		_sound.play_se(AssetIds.CARD_PLAYED_SE)
	else:
		# 画面の作った要求が受け付けられないのは、画面と状態がずれたとき。状態は変わっていないので描き直すだけにする。
		push_warning("カードを使えませんでした：%s" % str(request.playable))

	_on_state_changed()


func _on_end_turn_pressed() -> void:
	if not _accepts_hero_input():
		return

	var selection := PoolSaveSelection.create(_battle())
	if selection == null:
		return
	if not selection.is_needed():
		var none: Array[int] = []
		_end_hero_turn(none)
		return

	_open_modal(SaveDialog.create(selection, _end_hero_turn, _close_modal))


func _end_hero_turn(saved: Array[int]) -> void:
	_close_modal()
	if _session.try_end_hero_turn(saved):
		_sound.play_se(AssetIds.TURN_ENDED_SE)
	else:
		push_warning("ターンを終えられませんでした：保存 %s" % str(saved))

	_on_state_changed()


## 戦闘の状態が変わった後の共通の処理。決着したら知らせ、敵の手番になったら敵ターンを進める。
func _on_state_changed() -> void:
	_queue_render()
	var battle := _battle()
	if battle.is_over() and not _battle_end_notified:
		_battle_end_notified = true
		_sound.play_se(AssetIds.BATTLE_ENDED_SE)

	if not battle.is_over() and battle.active_side == Side.ENEMY and not _enemy_running and _enemy_error.is_empty():
		_run_enemy_turn()


## 敵ターンを、間合いを取りながら1つずつ進める（敵が何をするかは進め役と敵の選び方が決める）。進行中は英雄の入力を止める。
## 進行できなければ（使用回数の上限など）黙って止めず、エラーを表示してログと開発用パネルは見られるままにする。
func _run_enemy_turn() -> void:
	_enemy_running = true
	_queue_render()
	_enemy_timer.start()


func _on_enemy_timer_timeout() -> void:
	var result := _session.step_enemy()
	if result.kind == EnemyStepResult.FAILED:
		# 画面に表示するエラーと、調査用のログに分けて残す。
		_enemy_error = result.error
		push_error("敵の進行でエラー：%s" % result.error)
	elif result.kind == EnemyStepResult.PLAYED:
		_sound.play_se(AssetIds.ENEMY_ACTED_SE)

	_queue_render()
	if _enemy_error.is_empty() and not _battle().is_over() and _battle().active_side == Side.ENEMY:
		return

	_enemy_timer.stop()
	_enemy_running = false
	_on_state_changed()


func _side_name(side: int) -> String:
	return "英雄" if side == Side.HERO else _enemy.name


## 戦闘ログの入口。敵ターンの進行中・エラー後・決着後も開ける。
func _render_log_button() -> void:
	var button := Widgets.button("戦闘ログ", false, 12)
	Widgets.place(button, 1257, 413, 85, 33)
	button.pressed.connect(_open_log)
	_board.add_child(button)


## ラン中メニューのボタン。英雄の操作を受け付ける間か、敵の進行のエラーで止まっている間だけ開ける
## （敵ターンの進行中・決着後・別の画面を開いている間は開かない）。
func _render_menu_button() -> void:
	var button := Widgets.button("メニュー", false, 13)
	Widgets.place(button, 1252, 26, 90, 34)
	var error_idle: bool = not _enemy_error.is_empty() and _modal == null and _log_dialog == null
	button.disabled = not (_accepts_hero_input() or error_idle) or _left
	button.pressed.connect(_open_menu)
	_board.add_child(button)


func _open_menu() -> void:
	if _modal != null or _left:
		return

	_open_modal(RunMenu.create(_close_modal, _leave.bind(_suspend), _leave.bind(_abandon)))


func _open_retire_confirm() -> void:
	if _modal != null or _left:
		return

	_open_modal(RunMenu.create_retire_confirm(_close_modal, _leave.bind(_abandon)))


func _open_log() -> void:
	if _log_dialog != null:
		return

	_log_dialog = LogDialog.create(_session.log, _side_name, _close_log)
	add_child(_log_dialog)
	_queue_render()


func _close_log() -> void:
	if _log_dialog == null:
		return

	_log_dialog.hide()
	_log_dialog.queue_free()
	_log_dialog = null
	_queue_render()


## 決着の表示。暗幕で戦闘の画面を止め、先へ進む（勝てばマップへ、負ければランの終わりへ）かログを選べる。
func _render_result() -> void:
	var winner: Variant = _battle().winner
	if winner == null:
		return

	var result := Modal.with_width(380)
	var won: bool = winner == Side.HERO
	result.add_centered_label("勝利" if won else "敗北", 36, Palette.GOLD if won else Palette.ERROR)
	result.add_centered_label("%sを倒した" % _enemy.name if won else "%sに倒された" % _enemy.name, 14, Palette.TEXT)
	result.add_centered_label("ターン %d　乱数の種 %d" % [_session.turn, _session.seed_value], 12, Palette.MUTED)
	var next := Widgets.button("マップへ戻る" if won else "ランを終える", true)
	next.custom_minimum_size = Vector2(0, 40)
	# 結果の反映と画面の切り替えは1回だけにする（二重に押されても、描き直した後に押されても2回反映しない）。
	var battle := _battle()
	next.pressed.connect(func() -> void:
		next.disabled = true
		_leave(func() -> void: _finished.call(battle)))
	result.content.add_child(next)
	var log_button := Widgets.button("戦闘ログを見る", false, 13)
	log_button.pressed.connect(_open_log)
	result.content.add_child(log_button)
	_board.add_child(result)


func _render_enemy_error() -> void:
	if _enemy_error.is_empty():
		return

	var banner := Widgets.panel(Widgets.box(Color("#3a1f22f0"), Palette.ERROR, 1, 6, 10))
	Widgets.place(banner, 383, 404, 600, 60)
	var line := Widgets.row(12)
	var message := Widgets.wrapped_label("敵の進行でエラー：%s" % _enemy_error, 13, Palette.ERROR)
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(message)
	var back := Widgets.button("ランをやめる", false, 13)
	# 実質リタイア（結果はリタイア扱い・保存は消える）なので、ラン中メニューのリタイアと同じ確認を通す。
	back.pressed.connect(_open_retire_confirm)
	line.add_child(back)
	banner.add_child(line)
	_board.add_child(banner)


## 戦闘の画面から出る通知（決着の反映・ランをやめる）を、この画面で1回だけ行う。
func _leave(notify: Callable) -> void:
	if _left:
		return

	_left = true
	notify.call()


func _open_modal(modal: Modal) -> void:
	_modal = modal
	add_child(modal)
	_queue_render()


## 開いている画面を閉じる。押されたボタンの処理中でも安全なよう、解放はフレームの終わりに任せ、すぐ隠して入力を止める。
func _close_modal() -> void:
	if _modal == null:
		return

	_modal.hide()
	_modal.queue_free()
	_modal = null
	_queue_render()
