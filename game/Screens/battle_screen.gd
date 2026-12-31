class_name BattleScreen
extends Control
## 英雄と敵1体の戦闘画面（M4-UI-001 の一部）。戦闘の進め役（BattleSession）を1つ持ち、操作のたびに表示を状態から更新する。
## 見た目と配置は BattleScreen.tscn と Theme（盤面の枠・手札置き場・敵／英雄の情報・敵マナ欄・ボタン・決着の表示などの骨格は常駐ノード）、ここは状態の反映と入力だけ。
## カード・待機効果のチップ・敵の公開カード・玉などの可変部分は部品シーンで、IDで既存のノードを使い回して内容だけ更新する（画面全体の消去・再構築をしない）。
## ルールの判断（使えるか・どの支払いが合法か・保存できるか・敵が何をするか）は core に聞き、ここでは表示と入力だけを扱う。
## 左下の英雄欄に、英雄の刻印（条件と効果の文）を出す。マナの玉は指すと詳細（色・持越・強化など）を出し、新しく使えるようになったマナは短い移動演出で入る。
## 別の画面として出すもの（ラン中メニュー RunMenu・マナ保存 SaveDialog・戦闘ログ LogDialog）は、まだコード構築のモーダルで、この画面の上に重ねて開く。
## カード使用 PlayDialog はシーン方式で、詳細・支払い・使う前の必要選択（追加の支払い・点火の返却対象・剥奪の破壊対象など）を1画面で選ぶ。

const SCENE_PATH: String = "res://Screens/BattleScreen.tscn"
## 袋の玉・プールの玉・使えるマナの玉の直径（部品 ManaOrb への指定）。
const _AVAILABLE_ORB_DIAMETER: float = 28.0
const _POOL_ORB_DIAMETER: float = 23.0
const _BAG_ORB_DIAMETER: float = 20.0
## 手番の表示の文字の型バリエーション（Theme）。
const _INDICATOR_HERO: StringName = &"BattleIndicatorHeroLabel"
const _INDICATOR_ENEMY: StringName = &"BattleIndicatorEnemyLabel"
const _INDICATOR_VICTORY: StringName = &"BattleIndicatorVictoryLabel"
const _INDICATOR_DEFEAT: StringName = &"BattleIndicatorDefeatLabel"
const _RESULT_VICTORY: StringName = &"BattleResultVictoryLabel"
const _RESULT_DEFEAT: StringName = &"BattleResultDefeatLabel"

var _session: BattleSession = null
var _enemy: EnemyDefinition = null
var _style: int = CardStyle.POWER
var _hero_max_hp: int = 0
var _modal: Control = null
var _log_dialog: LogDialog = null
var _play_dialog: PlayDialog = null
var _finished: Callable = Callable()
var _abandon: Callable = Callable()
var _suspend: Callable = Callable()
## 戦闘シミュレーション（M4-SIM-001）か。そうなら、メニュー・結果の文言と操作をシミュレーション用にする。
## 循環制で、列の先として見せる枚数。
const QUEUE_PREVIEW: int = 3

var _simulation: bool = false
## 3流派プール検証（M4-SIM-002）か。そうなら、英雄の流派と、デッキ全体の順番の表示（デッキ確認）を出す。
var _pool_simulation: bool = false
var _on_rematch: Callable = Callable()
var _on_exit_simulation: Callable = Callable()
var _battle_end_notified: bool = false
var _left: bool = false
var _render_queued: bool = false
var _enemy_running: bool = false
var _enemy_error: String = ""
## 「ID → 部品」の対応（手札のカード・敵の公開カード・敵の特性）。
var _hand_views: Dictionary = {}
var _enemy_playable_views: Dictionary = {}
var _trait_views: Dictionary = {}
## 袋の色ごとの玉の置き場とその残数のラベル。
var _bag_rows: Array[Dictionary] = []
## 前回の表示で使えるマナにあったマナのID（新しく入ったマナにだけ移動演出をかける）。
var _shown_available_ids: Dictionary = {}

@onready var _sound: SoundPlayer = %SoundPlayer
@onready var _enemy_timer: Timer = %EnemyTimer
@onready var _turn_label: Label = %TurnLabel
@onready var _seed_label: Label = %SeedLabel
@onready var _turn_indicator_label: Label = %TurnIndicatorLabel
@onready var _enemy_name_label: Label = %EnemyNameLabel
@onready var _enemy_hp_label: Label = %EnemyHpLabel
@onready var _enemy_hp_bar: ProgressBar = %EnemyHpBar
@onready var _enemy_effect_chips: PendingEffectChips = %EnemyEffectChips
@onready var _enemy_barrier_label: Label = %EnemyBarrierLabel
@onready var _enemy_playables: Control = %EnemyPlayables
@onready var _trait_panel: Control = %TraitPanel
@onready var _trait_list: Control = %TraitList
@onready var _enemy_portrait: ArtFrame = %EnemyPortrait
@onready var _enemy_mana: EnemyManaPanel = %EnemyMana
@onready var _available_orbs: Control = %AvailableOrbs
@onready var _available_empty_label: Label = %AvailableEmptyLabel
@onready var _pool_orbs: Control = %PoolOrbs
@onready var _bag_total_label: Label = %BagTotalLabel
@onready var _special_bag_row: Control = %SpecialBagRow
@onready var _special_bag_orbs: Control = %SpecialBagOrbs
@onready var _special_bag_count_label: Label = %SpecialBagCountLabel
@onready var _hero_name_label: Label = %HeroNameLabel
@onready var _hero_hp_label: Label = %HeroHpLabel
@onready var _hero_hp_bar: ProgressBar = %HeroHpBar
@onready var _hero_effect_chips: PendingEffectChips = %HeroEffectChips
@onready var _hero_barrier_label: Label = %HeroBarrierLabel
@onready var _hero_inscription_label: Label = %HeroInscriptionLabel
@onready var _hand_container: Control = %HandContainer
@onready var _queue_panel: Control = %QueuePanel
@onready var _queue_label: Label = %QueueLabel
@onready var _end_turn_button: Button = %EndTurnButton
@onready var _log_button: Button = %LogButton
@onready var _deck_button: Button = %DeckButton
@onready var _menu_button: Button = %MenuButton
@onready var _enemy_error_banner: Control = %EnemyErrorBanner
@onready var _error_message_label: Label = %ErrorMessageLabel
@onready var _abandon_button: Button = %AbandonButton
@onready var _result_overlay: Control = %ResultOverlay
@onready var _result_title_label: Label = %ResultTitleLabel
@onready var _result_detail_label: Label = %ResultDetailLabel
@onready var _result_note_label: Label = %ResultNoteLabel
@onready var _next_button: Button = %NextButton
@onready var _result_log_button: Button = %ResultLogButton
@onready var _result_menu_button: Button = %ResultMenuButton
@onready var _dev_panel: DevPanel = %DevPanel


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
	return _create_screen(hero, hero_max_hp, style, enemy, seed_value, null, finished, abandon, suspend)


## 戦闘シミュレーション（M4-SIM-001）の戦闘画面。ランを持たず、構成は BattleSimulation の定義から作る。
## seed_value は戦闘の乱数の種（再戦ごとに呼び出し側が新しい種を渡す）。
## on_rematch は結果の「再戦」、on_exit は戦闘中メニュー・結果の「メニューへ戻る」を確定したときに、それぞれ1回だけ呼ぶ。
## 構成を作れなければ、エラーにして null を返す。
## circulation_hand_size が0なら回数制、CirculationHandRule.HAND_SIZES のどれかなら、その枚数の手札の循環制。
static func create_simulation(seed_value: int, on_rematch: Callable, on_exit: Callable, circulation_hand_size: int = 0) -> BattleScreen:
	var built: Dictionary = BattleSimulation.create_hero() if circulation_hand_size == 0 else BattleSimulation.create_circulation_hero(circulation_hand_size)
	if built.is_empty():
		push_error("戦闘シミュレーションの構成を作れません。")
		return null
	var screen := _create_screen(built["hero"], BattleSimulation.HERO_HP, CardStyle.POWER, BattleSimulation.enemy(), seed_value, built["rule"], Callable(), Callable(), Callable())
	if screen == null:
		return null
	screen._simulation = true
	screen._on_rematch = on_rematch
	screen._on_exit_simulation = on_exit
	return screen


## 3流派プール検証（M4-SIM-002）の戦闘画面。選んだ流派（力・護・技）のプールから seed_value でデッキを作り、手札3枚の循環制（待機キュー）で戦う。
## 再戦は on_rematch で呼び出し側が新しい種・同じ流派で作り直す。構成を作れなければ、エラーにして null を返す。
static func create_pool_simulation(seed_value: int, style: int, on_rematch: Callable, on_exit: Callable) -> BattleScreen:
	var built: Dictionary = BattleSimulation.create_pool_hero(style, seed_value)
	if built.is_empty():
		push_error("3流派プール検証の構成を作れません。")
		return null
	var screen := _create_screen(built["hero"], BattleSimulation.HERO_HP, style, BattleSimulation.enemy(), seed_value, built["rule"], Callable(), Callable(), Callable())
	if screen == null:
		return null
	screen._simulation = true
	screen._pool_simulation = true
	screen._on_rematch = on_rematch
	screen._on_exit_simulation = on_exit
	return screen


static func _create_screen(
		hero: CombatantSetup,
		hero_max_hp: int,
		style: int,
		enemy: EnemyDefinition,
		seed_value: int,
		hand_rule: HeroHandRule,
		finished: Callable,
		abandon: Callable,
		suspend: Callable) -> BattleScreen:
	var session := BattleSession.create(hero, enemy.setup, enemy.strategy, seed_value, hand_rule)
	if session == null:
		return null

	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as BattleScreen
	screen._session = session
	screen._enemy = enemy
	screen._style = style
	screen._hero_max_hp = hero_max_hp
	screen._finished = finished
	screen._abandon = abandon
	screen._suspend = suspend
	return screen


func _ready() -> void:
	# 開発用パネルは開発ビルド（エディタからの実行・デバッグ書き出し）でだけ使う。
	if not OS.is_debug_build():
		_dev_panel.queue_free()
		_dev_panel = null

	_bag_rows = [
		{"color": ManaColor.RED, "orbs": %RedBagOrbs, "count": %RedBagCountLabel},
		{"color": ManaColor.BLUE, "orbs": %BlueBagOrbs, "count": %BlueBagCountLabel},
		{"color": ManaColor.YELLOW, "orbs": %YellowBagOrbs, "count": %YellowBagCountLabel},
	]
	# 状態が変わっても変わらない表示は、ここで1回だけ入れる。
	_seed_label.text = "乱数の種 %d" % _session.seed_value
	_enemy_name_label.text = _enemy.name
	_enemy_portrait.show_art(AssetIds.portrait(_enemy.id), "%s\n（立ち絵）" % _enemy.name)
	_hero_name_label.text = "英雄（%s）" % GameText.style(_style) if not _simulation else "英雄（戦闘シミュレーション）"
	if _pool_simulation:
		_hero_name_label.text = "英雄（検証・%s）" % GameText.style(_style)
	_deck_button.visible = _pool_simulation
	_deck_button.pressed.connect(_open_deck_dialog)
	_render_inscription()
	# 敵の行動は間合いを取りながら1つずつ進める（間合いはシーンの Timer の wait_time）。画面が解放されれば、タイマーも一緒に止まる。
	_enemy_timer.timeout.connect(_on_enemy_timer_timeout)
	_end_turn_button.pressed.connect(_on_end_turn_pressed)
	_log_button.pressed.connect(_open_log)
	_menu_button.pressed.connect(_open_menu)
	_abandon_button.pressed.connect(_open_retire_confirm)
	_next_button.pressed.connect(_on_next_pressed)
	_result_log_button.pressed.connect(_open_log)
	_result_menu_button.pressed.connect(_on_result_menu_pressed)
	_result_menu_button.visible = _simulation
	if _simulation:
		_abandon_button.text = "メニューへ戻る"
	_render()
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
	return _modal == null and _log_dialog == null and _play_dialog == null and not _enemy_running and _enemy_error.is_empty() \
		and not _battle().is_over() and _battle().active_side == Side.HERO


## 表示の更新を次のフレームの頭に1回だけ行う（押されたボタンの処理中に、状態を書き換えない）。
func _queue_render() -> void:
	if _render_queued:
		return

	_render_queued = true
	_render_now.call_deferred()


func _render_now() -> void:
	_render_queued = false
	_render()


## 状態を表示へ反映する。常駐ノードの文字・値・表示の切り替えと、可変部分の部品の更新だけを行う（ノードの作り直しはしない）。
func _render() -> void:
	_render_header()
	_render_enemy()
	_render_enemy_mana()
	_render_mana_tray()
	_render_bag()
	_render_hero()
	_render_hand()
	_render_queue()
	_render_buttons()
	_render_enemy_error()
	_render_result()
	if _dev_panel != null:
		_dev_panel.refresh(_session, _side_name)


func _render_header() -> void:
	_turn_label.text = "ターン %d" % _session.turn
	var battle := _battle()
	if battle.winner == Side.HERO:
		_turn_indicator_label.text = "勝利"
		_turn_indicator_label.theme_type_variation = _INDICATOR_VICTORY
	elif battle.winner == Side.ENEMY:
		_turn_indicator_label.text = "敗北"
		_turn_indicator_label.theme_type_variation = _INDICATOR_DEFEAT
	elif battle.active_side == Side.HERO:
		_turn_indicator_label.text = "あなたの手番"
		_turn_indicator_label.theme_type_variation = _INDICATOR_HERO
	else:
		_turn_indicator_label.text = "敵の手番"
		_turn_indicator_label.theme_type_variation = _INDICATOR_ENEMY


func _render_enemy() -> void:
	var enemy := _battle().enemy
	_enemy_hp_label.text = "HP %d / %d" % [enemy.hp, _enemy.setup.hp]
	_show_bar(_enemy_hp_bar, enemy.hp, _enemy.setup.hp)
	_enemy_barrier_label.text = "バリア %d" % enemy.barrier
	_enemy_effect_chips.show_effects(enemy.pending_effects)

	# 使えるもの（コストの玉＋名前と効果の文）。王の手札のカードは名前を添え、敵の手番の間は使用済みを暗くする
	# （固有行動は何度でも使えるので暗くならない。英雄の手番の間、敵の使用済みは前の敵ターンのものなので出さない）。
	var playables := enemy.playables
	var ids: Array[String] = []
	for playable in playables:
		ids.append(str(playable.key))
	PartSync.sync(_enemy_playables, _enemy_playable_views, ids, func(_id: String) -> Node: return EnemyPlayableView.create())
	for i in playables.size():
		var dimmed: bool = _battle().active_side == Side.ENEMY and enemy.is_used(playables[i].key)
		(_enemy_playable_views[ids[i]] as EnemyPlayableView).show_playable(playables[i], dimmed)

	_render_enemy_traits()


## 敵の特性（王の号令など）と、その今の状態。状態は敵の手番の間だけ出す（英雄の手番の間、敵の履歴は前の敵ターンのもの）。
## 英雄の手番の間に状態が変わる特性（反照の鎧・砕鐘の儀）は、常に出す。
func _render_enemy_traits() -> void:
	var enemy := _battle().enemy
	_trait_panel.visible = not enemy.traits.is_empty()
	var raw: Array[String] = []
	for trait_instance in enemy.traits:
		raw.append(TraitText.name_of(trait_instance))

	var ids := PartSync.unique_ids(raw)
	PartSync.sync(_trait_list, _trait_views, ids, func(_id: String) -> Node: return TraitView.create())
	for i in enemy.traits.size():
		var state: Variant = null
		if not _battle().is_over() and (_battle().active_side == Side.ENEMY or TraitText.shows_state_outside_owner_turn(enemy.traits[i])):
			state = TraitText.state_of(enemy.traits[i], enemy)
		(_trait_views[ids[i]] as TraitView).show_trait(enemy.traits[i], state)


## 右側の敵マナ欄（当ターン・持越・抽選順）。
func _render_enemy_mana() -> void:
	_enemy_mana.show_session(_session)


## 使えるマナ（持ち越し分は角型枠）とプール。英雄の手番でなければ、使えるマナは空。
func _render_mana_tray() -> void:
	var hero := _battle().hero
	var available := hero.available_mana
	var shown: Dictionary = {}
	ManaOrb.sync(_available_orbs, available.size(), func(orb: ManaOrb, i: int) -> void:
		orb.show_mana(available[i], _AVAILABLE_ORB_DIAMETER)
		orb.show_detail(GameText.mana(available[i]))
		shown[available[i].id] = true
		if not _shown_available_ids.has(available[i].id):
			orb.play_arrival())
	_shown_available_ids = shown
	_available_empty_label.visible = available.is_empty()

	# プールは自ターンを終えるときに保存したマナ。次の自ターン開始で持ち越し分として使えるマナに移る。空きはプール上限まで空枠で示す。
	var pool := hero.pool
	var slot_count: int = maxi(pool.size(), hero.max_pool_size)
	ManaOrb.sync(_pool_orbs, slot_count, func(orb: ManaOrb, i: int) -> void:
		if i < pool.size():
			orb.show_mana(pool[i].with_carried(true), _POOL_ORB_DIAMETER)
			orb.show_detail("%s（プール。次の自ターンに持ち越す）" % GameText.mana(pool[i]))
		else:
			orb.show_empty_slot(_POOL_ORB_DIAMETER, true))


## 英雄の袋：色ごとの残数（引き済みは中抜き）と合計。将来の順は出さない（M4-BAT-002）。
## 白・爆弾は一時置換の個体なので、色の行とは別の行に個数ぶんの玉で出す（強化マナの個数も添える）。
func _render_bag() -> void:
	var bag := _battle().hero.bag
	_bag_total_label.text = "%d / %d" % [bag.remaining_count(), bag.refill_composition.size()]
	for row in _bag_rows:
		var color: int = row["color"]
		var total: int = bag.composition_count_of(color)
		var remaining: int = bag.count_of(color)
		ManaOrb.sync(row["orbs"], total, func(orb: ManaOrb, i: int) -> void:
			orb.show_bag(color, _BAG_ORB_DIAMETER, i >= remaining)
			orb.show_detail("%s（袋。%s）" % [GameText.color(color), "引き済み" if i >= remaining else "残り"]))
		(row["count"] as Label).text = str(remaining)

	var specials: Array[int] = []
	for face in [ManaColor.WHITE, BagToken.BOMB]:
		for token in bag.tokens():
			if BagToken.face(token) == face:
				specials.append(token)
	var enhanced: int = bag.enhanced_count()
	_special_bag_row.visible = not specials.is_empty() or enhanced > 0
	ManaOrb.sync(_special_bag_orbs, specials.size(), func(orb: ManaOrb, i: int) -> void: orb.show_token(specials[i], _BAG_ORB_DIAMETER))
	_special_bag_count_label.text = "強化%d" % enhanced if enhanced > 0 else ""


func _render_hero() -> void:
	var hero := _battle().hero
	_hero_hp_label.text = "HP %d / %d" % [hero.hp, _hero_max_hp]
	_show_bar(_hero_hp_bar, hero.hp, _hero_max_hp)
	# 反撃値（M4-SIM-002）は持っている間だけ添える。
	_hero_barrier_label.text = "バリア %d" % hero.barrier if hero.counter <= 0 else "バリア %d　反撃 %d" % [hero.barrier, hero.counter]
	_hero_effect_chips.show_effects(hero.pending_effects)


## 英雄の刻印（ランの刻印の条件と効果）。持たなければ「刻印なし」。文は長いので、欄に収まらない分は指したときの詳細で読む。
func _render_inscription() -> void:
	var inscription := _battle().hero.inscription
	var text: String = "刻印なし"
	if inscription != null:
		text = "刻印　%s" % KingInfoDialog.inscription_text(inscription)
	_hero_inscription_label.text = text
	_hero_inscription_label.tooltip_text = text


## HPのバーの値。最大が0以下なら空にする。
static func _show_bar(bar: ProgressBar, value: int, max_value: int) -> void:
	bar.max_value = maxi(max_value, 1)
	bar.value = clampi(value, 0, maxi(max_value, 0))


## 手札。同じカード（キー）には同じ部品を使い回し、内容（使用済み・使えるか）だけ更新する。
func _render_hand() -> void:
	var hero := _battle().hero
	var ids: Array[String] = []
	for card in hero.playables:
		ids.append(str(card.key))

	PartSync.sync(_hand_container, _hand_views, ids, _create_card_view)
	for i in hero.playables.size():
		var card := hero.playables[i] as CardInstance
		# 使えるかは合法な支払いがあるか（使用済み・同名の待機効果・マナの不足は core が判定する）。
		var playable: bool = _accepts_hero_input() and not PaymentOptions.options_for(_battle(), card.key).is_empty()
		# 回数制（戦闘シミュレーション）のときだけ、残りの使用回数を出す。
		var uses: int = -1
		if _session.hand_rule is UsageCountHandRule:
			uses = (_session.hand_rule as UsageCountHandRule).remaining_uses(card.key)
		var free: bool = hero.column != null and hero.column.is_free(card.key)
		var note: String = PlayableText.current_note(card, hero)
		if free:
			note = "このターンコスト0" if note == "" else "%s／このターンコスト0" % note
		(_hand_views[ids[i]] as CardView).show_card(card, hero.is_used(card.key), playable, uses, card.current_cost(hero), note, free)


## 循環制（戦闘シミュレーション）のときだけ、列の先（次に手札へ入るカード）を出す。
func _render_queue() -> void:
	var waiting := _session.hand_rule as WaitingQueueHandRule
	if waiting != null:
		_render_waiting_queue(waiting)
		return
	var rule := _session.hand_rule as CirculationHandRule
	_queue_panel.visible = rule != null
	if rule == null:
		return

	var names: PackedStringArray = []
	for card in rule.upcoming(QUEUE_PREVIEW):
		names.append((card as CardInstance).definition.name)
	_queue_label.text = "列の先\n%s" % "\n".join(names)


## 3流派プール検証：デッキの先頭（次に手札へ入る順）と、デッキ・使用済みの枚数。全体の順番は「デッキ確認」で見る。
func _render_waiting_queue(rule: WaitingQueueHandRule) -> void:
	_queue_panel.visible = true
	var names: PackedStringArray = []
	for card in rule.upcoming(QUEUE_PREVIEW):
		names.append((card as CardInstance).definition.name)
	_queue_label.text = "デッキ%d／済%d\n%s" % [rule.deck_cards().size(), rule.used_cards().size(), "\n".join(names)]


## 3流派プール検証：デッキ全カードの順番と使用済みを見る。
func _open_deck_dialog() -> void:
	var rule := _session.hand_rule as WaitingQueueHandRule
	if rule == null or _modal != null or _log_dialog != null or _play_dialog != null or _left:
		return

	_open_modal(DeckOrderDialog.create(_battle().hero.playables, rule, _close_modal))


func _create_card_view(id: String) -> Node:
	var view := CardView.create()
	view.pressed.connect(_on_card_pressed.bind(id))
	return view


func _on_card_pressed(id: String) -> void:
	for card in _battle().hero.playables:
		if str(card.key) == id:
			_open_play_dialog(card as CardInstance)
			return


## ターン終了・戦闘ログ・メニューのボタンの状態。
## メニューは英雄の操作を受け付ける間か、敵の進行のエラーで止まっている間だけ開ける（敵ターンの進行中・決着後・別の画面を開いている間は開かない）。
## 戦闘ログの入口は、敵ターンの進行中・エラー後・決着後も開ける。
func _render_buttons() -> void:
	_end_turn_button.disabled = not _accepts_hero_input()
	var error_idle: bool = not _enemy_error.is_empty() and _modal == null and _log_dialog == null
	_menu_button.disabled = not (_accepts_hero_input() or error_idle) or _left


func _open_play_dialog(card: CardInstance) -> void:
	if not _accepts_hero_input():
		return

	var dialog := PlayDialog.create(_battle(), card, _play_hero, _close_play_dialog)
	if dialog == null:
		return
	_play_dialog = dialog
	add_child(dialog)
	_queue_render()


## カード使用の画面を閉じる。押されたボタンの処理中でも安全なよう、解放はフレームの終わりに任せ、すぐ隠して入力を止める。
func _close_play_dialog() -> void:
	if _play_dialog == null:
		return

	_play_dialog.hide()
	_play_dialog.queue_free()
	_play_dialog = null
	_queue_render()


func _play_hero(request: PlayRequest) -> void:
	_close_play_dialog()
	if _session.try_play_hero(request):
		_sound.play_se(AssetIds.CARD_PLAYED_SE)
	else:
		# 画面の作った要求が受け付けられないのは、画面と状態がずれたとき。状態は変わっていないので表示を更新するだけにする。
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


func _open_menu() -> void:
	if _modal != null or _left:
		return

	if _simulation:
		var dialog := SimulationMenuDialog.create(_close_modal, _leave.bind(_on_exit_simulation))
		_open_modal(dialog)
		return
	_open_modal(RunMenu.create(_close_modal, _leave.bind(_suspend), _leave.bind(_abandon)))


func _open_retire_confirm() -> void:
	if _modal != null or _left:
		return

	# 敵の進行のエラーで続けられないとき。シミュレーションにはランがないので、確認なしでメニューへ戻る。
	if _simulation:
		_leave(_on_exit_simulation)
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
	_result_overlay.visible = winner != null
	if winner == null:
		return

	var won: bool = winner == Side.HERO
	_result_title_label.text = "勝利" if won else "敗北"
	_result_title_label.theme_type_variation = _RESULT_VICTORY if won else _RESULT_DEFEAT
	_result_detail_label.text = "%sを倒した" % _enemy.name if won else "%sに倒された" % _enemy.name
	_result_note_label.text = "ターン %d　乱数の種 %d" % [_session.turn, _session.seed_value]
	if _simulation:
		_next_button.text = "再戦"
	else:
		_next_button.text = "マップへ戻る" if won else "ランを終える"


## 結果の反映と画面の切り替えは1回だけにする（二重に押されても、更新の後に押されても2回反映しない）。
func _on_next_pressed() -> void:
	if _left or not _battle().is_over():
		return

	_next_button.disabled = true
	if _simulation:
		_result_menu_button.disabled = true
		_leave(_on_rematch)
		return
	var battle := _battle()
	_leave(func() -> void: _finished.call(battle))


## 戦闘シミュレーションの結果の「メニューへ戻る」。
func _on_result_menu_pressed() -> void:
	if _left or not _battle().is_over():
		return

	_next_button.disabled = true
	_result_menu_button.disabled = true
	_leave(_on_exit_simulation)


func _render_enemy_error() -> void:
	_enemy_error_banner.visible = not _enemy_error.is_empty()
	if not _enemy_error.is_empty():
		_error_message_label.text = "敵の進行でエラー：%s" % _enemy_error


## 戦闘の画面から出る通知（決着の反映・ランをやめる）を、この画面で1回だけ行う。
func _leave(notify: Callable) -> void:
	if _left:
		return

	_left = true
	notify.call()


func _open_modal(modal: Control) -> void:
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
