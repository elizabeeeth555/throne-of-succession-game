class_name MapScreen
extends Control
## 簡易のマップ画面（M4-MAP-001）：マスと接続線、現在地、選べる次のマス、通過したマスと閉じたマスを表示し、選んだマスへ入る。見た目と配置は MapScreen.tscn、ここは状態の反映と入力だけ。
## マスの置き場所（スロット Slot_行_枝）と線の色・太さはシーンが決める。ここはスロットへマスの部品（MapNodeButton）を入れ、状態を反映する。
## 移動できるか・枝が閉じたかはランの状態（RunState.choices・RunState.is_closed）に聞き、ここでは表示と入力だけを扱う。
## 霧・ズーム・ドラッグ・王情報の閲覧（M4-MAP-002）は扱わない。
## マス周りは「マスをクリック → 移動確認 → そのマスの画面」の形にそろえる（#50）。戦闘のマスは確認の後すぐに戦闘画面になるので、この画面は戦闘のマスの案内を出さない。
## 戦闘以外のマスに入った後は、イベント画面（見出しと「通過する」）を上に重ねて出す（王門の支度場は専用画面 KingsGateScreen へ移るので、ここでは出さない。M4-SHOP-003）。
## 「編成」ボタンでマップ滞在時（マスを選ぶ段階）だけ編成モーダル（DeckDialog。M4-DECK-001）を開く。イベント画面の間は押せない（王門の支度場での編成は KingsGateScreen の「編成」から行う）。入れ替えはその場で反映し、この画面は出し直さない。
## ラン中メニュー（RunMenu）はイベント画面を出している間も開ける（RunMenu は戦闘画面と共有する別の画面で、コード構築のまま）。
## ランが終わった後はこの画面ではなく結果画面（ResultScreen）を出す。

const SCENE_PATH: String = "res://Screens/MapScreen.tscn"

var _run: RunState = null
var _enter: Callable = Callable()
var _pass_event: Callable = Callable()
var _suspend: Callable = Callable()
var _retire: Callable = Callable()
var _swap_cards: Callable = Callable()
var _acted: bool = false
var _menu: RunMenu = null
var _deck_dialog: DeckDialog = null

@onready var _link_layer: MapLinkLayer = %LinkLayer
@onready var _slots: Control = %Slots
@onready var _progress_label: Label = %ProgressLabel
@onready var _gold_label: Label = %GoldLabel
@onready var _legend_label: Label = %LegendLabel
@onready var _hero_name_label: Label = %HeroNameLabel
@onready var _hero_hp_label: Label = %HeroHpLabel
@onready var _hero_hp_bar: ProgressBar = %HeroHpBar
@onready var _deck_label: Label = %DeckLabel
@onready var _bag_label: Label = %BagLabel
@onready var _defeated_label: Label = %DefeatedLabel
@onready var _dialog_layer: Control = %DialogLayer
@onready var _menu_button: Button = %MenuButton
@onready var _deck_button: Button = %DeckButton


## run は表示するラン。enter は次のマスを選んで入ると決めたときに、そのマスのID（MapNodeId）で呼ぶ。
## pass_event は戦闘以外のマス（王門の支度場を含む）に入った後、通過するときに呼ぶ。
## suspend・retire はラン中メニューで中断・リタイアを確定したときに呼ぶ。
## swap_cards は編成で2枚のカードの個体ID（first_id, second_id）を入れ替えるときに呼び、失敗の理由（成功なら空文字）を返す。呼び出し側がランを変えて保存する。
static func create(run: RunState, enter: Callable, pass_event: Callable, suspend: Callable, retire: Callable, swap_cards: Callable) -> MapScreen:
	if run == null:
		push_error("マップに表示するランが指定されていません。")
		return null
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as MapScreen
	screen._run = run
	screen._enter = enter
	screen._pass_event = pass_event
	screen._suspend = suspend
	screen._retire = retire
	screen._swap_cards = swap_cards
	return screen


func _ready() -> void:
	_show_header()
	for node in _run.map.nodes:
		_add_node(node)
	_link_layer.set_links(_build_links())
	_legend_label.text = "光っているマスから次に進むマスを選ぶ" if _run.phase == RunPhase.MAP else ""
	_show_hero_panel()

	# 戦闘以外のマスに入った後だけ、イベント画面を重ねる。次のマスを選ぶ段階では何も重ねない（戦闘のマスではこの画面を出さない）。
	# メニューボタンはシーンの末尾にあり、ここへ重ねたイベント画面より上に出るので、イベント画面を出している間もメニューを開ける。
	if _run.phase == RunPhase.EVENT:
		_add_event_dialog()

	_menu_button.pressed.connect(_open_menu)
	_deck_button.disabled = _run.phase != RunPhase.MAP
	_deck_button.pressed.connect(_open_deck)


func _show_header() -> void:
	var row: int = 0 if _run.current == null else _run.current.row
	var progress: String = "出発前"
	if row > RunMap.LAST_ROW:
		progress = "王戦"
	elif row != 0:
		progress = "%02d / %d" % [row, RunMap.LAST_ROW]
	_progress_label.text = "進行 %s" % progress
	_gold_label.text = "所持金 %d" % _run.gold


func _show_hero_panel() -> void:
	_hero_name_label.text = "%s（%s）" % [_run.hero.name, GameText.style(_run.hero.style)]
	_hero_hp_label.text = "HP %d / %d" % [_run.hp, RunState.MAX_HP]
	_hero_hp_bar.max_value = RunState.MAX_HP
	_hero_hp_bar.value = _run.hp
	var deck := PackedStringArray()
	for card in _run.deck:
		deck.append(CardCatalog.get_definition(card.card).name + ("＋" if card.is_upgraded else ""))
	_deck_label.text = "デッキ　%s" % "・".join(deck)
	var bag := PackedStringArray()
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		var count: int = _run.bag.filter(func(m: PermanentMana) -> bool: return m.color == color).size()
		if count > 0:
			bag.append("%s%d" % [GameText.color(color), count])
	_bag_label.text = "袋　%s" % "・".join(bag)
	_defeated_label.text = "撃破 %d" % _run.defeated


## マスの部品を、シーンが用意した置き場所（スロット）へ入れる。
func _add_node(node: MapNode) -> void:
	var slot := _slot_of(node.id)
	if slot == null:
		return

	var state := _state_of(node.id)
	var button := MapNodeButton.create(node, state)
	if state == MapNodeButton.State.CHOICE:
		button.pressed.connect(_open_detail.bind(node))
	slot.add_child(button)


func _build_links() -> Array[Dictionary]:
	var links: Array[Dictionary] = []
	for node in _run.map.nodes:
		for next in _run.map.next_of(node.id):
			var from_slot := _slot_of(node.id)
			var to_slot := _slot_of(next.id)
			if from_slot == null or to_slot == null:
				continue
			links.append({"from": _center_of(from_slot), "to": _center_of(to_slot), "kind": _link_kind(node.id, next.id)})
	return links


## マスの置き場所（スロット）。シーンに無いマスは表示できないので push_error して null。
func _slot_of(id: MapNodeId) -> Control:
	var slot := _slots.get_node_or_null("Slot_%02d_%d" % [id.row, id.lane]) as Control
	if slot == null:
		push_error("マップのシーンにマス %s の置き場所（Slot_%02d_%d）がありません。" % [id, id.row, id.lane])
	return slot


## スロットの中心（線の端）。スロットは左上アンカーなので、シーンに書かれたオフセットから求める（描画前でも値が決まっている）。
static func _center_of(slot: Control) -> Vector2:
	return Vector2((slot.offset_left + slot.offset_right) / 2.0, (slot.offset_top + slot.offset_bottom) / 2.0)


func _open_menu() -> void:
	if _acted or _menu != null:
		return

	_menu = RunMenu.create(
		_close_menu,
		func() -> void: _act(_suspend),
		func() -> void: _act(_retire))
	add_child(_menu)


## 編成モーダルを開く（マスを選ぶ段階だけ。戦闘・イベント中は開かない）。
func _open_deck() -> void:
	if _acted or _deck_dialog != null or _run.phase != RunPhase.MAP:
		return

	_deck_dialog = DeckDialog.create(_run, _swap_and_refresh)
	_deck_dialog.closed.connect(_close_deck)
	_dialog_layer.add_child(_deck_dialog)


func _close_deck() -> void:
	if _deck_dialog == null:
		return
	_dialog_layer.remove_child(_deck_dialog)
	_deck_dialog.queue_free()
	_deck_dialog = null


## 入れ替えを呼び出し側へ頼み、成功したらこの画面のデッキ表示も更新する。
func _swap_and_refresh(first_id: int, second_id: int) -> String:
	var error: String = _swap_cards.call(first_id, second_id)
	if error.is_empty():
		_show_hero_panel()
	return error


func _close_menu() -> void:
	if _menu == null:
		return
	remove_child(_menu)
	_menu.queue_free()
	_menu = null


## この画面から先へ進む通知を1回だけ行う（移動確認・イベント画面のボタンとメニューのどちらから押されても）。
func _act(action: Callable) -> void:
	if _acted:
		return

	_acted = true
	action.call()


## 選べるマスの詳細（移動確認）。入るかやめるかを選ぶ。入る前から敵が決まっているマス（エリート戦・王戦）は敵名を出し、
## その敵の行動が準備中で代わりの敵の行動で戦う場合は、その注意書きを敵名と並べて出す。
func _open_detail(node: MapNode) -> void:
	if _acted:
		return

	var enemy_name: String = ""
	var substitute_note: String = ""
	if not node.enemy.is_empty():
		enemy_name = EnemyRoster.name_of(node.enemy)
		if EnemyCatalog.for_battle(node.enemy).is_substitute:
			substitute_note = "この敵の行動は準備中のため、%sの行動で戦う" % EnemyCatalog.soot_blade_sentry.name

	var dialog := MapNodeDetailDialog.create(_node_title(node), enemy_name, substitute_note)
	# 二重に押されても1回だけ進む。
	dialog.confirmed.connect(func() -> void:
		if _acted:
			return
		_acted = true
		_enter.call(node.id))
	add_child(dialog)


func _add_event_dialog() -> void:
	var node := _run.map.node_at(_run.current)
	var dialog := MapEventDialog.create(_node_title(node))
	# 二重に押されても1回だけ呼ぶ。
	dialog.passed.connect(_act.bind(_pass_event))
	_dialog_layer.add_child(dialog)


func _state_of(id: MapNodeId) -> int:
	if _run.current != null and _run.current.equals(id):
		return MapNodeButton.State.CURRENT

	if _index_of(_run.route, id) >= 0:
		return MapNodeButton.State.VISITED

	if _run.choices.any(func(n: MapNode) -> bool: return n.id.equals(id)):
		return MapNodeButton.State.CHOICE

	return MapNodeButton.State.CLOSED if _run.is_closed(id) else MapNodeButton.State.AHEAD


## 接続線の種類：通った線、今選べる線、閉じたマスへの線（通過済みの分岐を含む）、それ以外。
func _link_kind(from: MapNodeId, to: MapNodeId) -> int:
	var route := _run.route
	var from_index := _index_of(route, from)
	if from_index >= 0 and from_index + 1 < route.size() and route[from_index + 1].equals(to):
		return MapLinkLayer.Kind.ROUTE

	var from_is_current: bool = _run.current != null and _run.current.equals(from)
	if _run.is_closed(from) or _run.is_closed(to) or (from_index >= 0 and not from_is_current):
		return MapLinkLayer.Kind.CLOSED

	if from_is_current and _state_of(to) == MapNodeButton.State.CHOICE:
		return MapLinkLayer.Kind.CHOICE
	return MapLinkLayer.Kind.OPEN


static func _index_of(route: Array[MapNodeId], id: MapNodeId) -> int:
	for i in route.size():
		if route[i].equals(id):
			return i
	return -1


## 移動確認・イベント画面の見出し：番号と種類（王戦は「王戦」だけ）。
static func _node_title(node: MapNode) -> String:
	if node.id.row > RunMap.LAST_ROW:
		return GameText.row(node.id.row)
	return "%s　%s" % [GameText.row(node.id.row), GameText.node_kind(node.kind)]
