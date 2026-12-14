class_name MapScreen
extends Control
## 簡易のマップ画面（M4-MAP-001）：マスと接続線、現在地、選べる次のマス、通過したマスと閉じたマスを表示し、選んだマスへ入る。
## 移動できるか・枝が閉じたかはランの状態（RunState.choices・RunState.is_closed）に聞き、ここでは表示と入力だけを扱う。
## 霧・ズーム・ドラッグ・王情報の閲覧（M4-MAP-002）は扱わない。
## マス周りは「マスをクリック → 移動確認 → そのマスの画面」の形にそろえる（#50）。戦闘のマスは確認の後すぐに戦闘画面になるので、この画面は戦闘のマスの案内を出さない。
## 戦闘以外のマス（王門の支度場を含む）に入った後は、イベント画面（見出しと「通過する」）を上に重ねて出す。
## ラン中メニュー（RunMenu）はイベント画面を出している間も開ける。
## ランが終わった後はこの画面ではなく結果画面（ResultScreen）を出す。

const _NODE_WIDTH: float = 78.0
const _NODE_HEIGHT: float = 54.0
const _FIRST_COLUMN_X: float = 74.0
const _COLUMN_STEP: float = 92.0
const _MAP_CENTER_Y: float = 330.0

const _LINE_OPEN := Color("#687484")
const _LINE_CLOSED := Color("#3a4350")

## マスの見た目の状態。
enum NodeState {
	## 通過したマス（現在地を除く）。
	VISITED,
	## 現在地。
	CURRENT,
	## 今選べる次のマス。
	CHOICE,
	## 選ばなかった枝のマスなど、もう入れないマス。
	CLOSED,
	## この先で入れるマス。
	AHEAD,
}

var _run: RunState = null
var _enter: Callable = Callable()
var _pass_event: Callable = Callable()
var _suspend: Callable = Callable()
var _retire: Callable = Callable()
var _acted: bool = false
var _menu: RunMenu = null


## run は表示するラン。enter は次のマスを選んで入ると決めたときに、そのマスのID（MapNodeId）で呼ぶ。
## pass_event は戦闘以外のマス（王門の支度場を含む）に入った後、通過するときに呼ぶ。
## suspend・retire はラン中メニューで中断・リタイアを確定したときに呼ぶ。
static func create(run: RunState, enter: Callable, pass_event: Callable, suspend: Callable, retire: Callable) -> MapScreen:
	var screen := MapScreen.new()
	screen._run = run
	screen._enter = enter
	screen._pass_event = pass_event
	screen._suspend = suspend
	screen._retire = retire
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen._build()
	return screen


func _draw() -> void:
	for node in _run.map.nodes:
		for next in _run.map.next_of(node.id):
			var style := _line_style(node.id, next.id)
			draw_line(_center(node.id), _center(next.id), style[0], style[1], true)


func _build() -> void:
	_build_header()
	for node in _run.map.nodes:
		_add_node(node)

	_build_legend()
	_build_hero_panel()
	_build_overlay()

	# イベント画面の暗幕より上に置き、イベント画面を出している間もメニューを開けるようにする。
	var menu := Widgets.button("メニュー", false, 13)
	Widgets.place(menu, 1252, 26, 90, 34)
	menu.pressed.connect(_open_menu)
	add_child(menu)


func _build_header() -> void:
	var header := Widgets.column(2)
	Widgets.place(header, 24, 14, 400, 70)
	header.add_child(Widgets.label("THRONE OF SUCCESSION", 10, Palette.GOLD))
	header.add_child(Widgets.label("マップ", 25))
	add_child(header)

	var row: int = 0 if _run.current == null else _run.current.row
	var progress: String = "出発前"
	if row > RunMap.LAST_ROW:
		progress = "王戦"
	elif row != 0:
		progress = "%02d / %d" % [row, RunMap.LAST_ROW]
	var progress_label := Widgets.label("進行 %s" % progress, 18, Palette.GOLD_LIGHT)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Widgets.place(progress_label, 483, 30, 400, 30)
	add_child(progress_label)

	var gold := Widgets.label("所持金 %d" % _run.gold, 15)
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Widgets.place(gold, 1032, 34, 200, 24)
	add_child(gold)


func _add_node(node: MapNode) -> void:
	var state := _state_of(node.id)
	var center := _center(node.id)
	var button := Widgets.button(_node_text(node), false, 12)
	Widgets.place(button, center.x - (_NODE_WIDTH / 2), center.y - (_NODE_HEIGHT / 2), _NODE_WIDTH, _NODE_HEIGHT)
	var background: Color = Palette.BUTTON_BG
	var border: Color = Palette.BUTTON_BORDER
	var border_width: int = 1
	match state:
		NodeState.CURRENT:
			background = Color("#3a3324")
			border = Palette.GOLD_LIGHT
			border_width = 3
		NodeState.CHOICE:
			background = Palette.PRIMARY_BG
			border = Palette.GOLD_LIGHT
			border_width = 2
		NodeState.VISITED:
			background = Color("#2a3140")
			border = Palette.DIALOG_BORDER
		NodeState.CLOSED:
			background = Color("#1e2530")
			border = _LINE_CLOSED
	var box := Widgets.box(background, border, border_width, 6)
	var hover: StyleBoxFlat = box.duplicate()
	hover.border_color = Palette.GOLD_LIGHT
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("disabled", box)
	var text_color: Color = Palette.TEXT
	match state:
		NodeState.CLOSED:
			text_color = Color(Palette.MUTED, 0.45)
		NodeState.VISITED:
			text_color = Palette.MUTED
		NodeState.CHOICE, NodeState.CURRENT:
			text_color = Palette.PRIMARY_TEXT
	button.add_theme_color_override("font_disabled_color", text_color)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.disabled = state != NodeState.CHOICE
	if state == NodeState.CHOICE:
		button.pressed.connect(_open_detail.bind(node))

	add_child(button)

	# エリートの敵は入場前に確認できる（M4-MAP-001・M4-ENEMY-002）。
	if node.kind == MapNodeKind.ELITE_BATTLE and not node.enemy.is_empty():
		var name_color: Color = Color(Palette.MUTED, 0.45) if state == NodeState.CLOSED else Palette.ENEMY_HP
		var enemy_name := Widgets.label(EnemyRoster.name_of(node.enemy), 11, name_color)
		enemy_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Widgets.place(enemy_name, center.x - 60, center.y + (_NODE_HEIGHT / 2) + 2, 120, 16)
		add_child(enemy_name)

	if state == NodeState.CURRENT:
		var here := Widgets.label("現在地", 11, Palette.GOLD_LIGHT)
		here.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Widgets.place(here, center.x - 40, center.y - (_NODE_HEIGHT / 2) - 18, 80, 16)
		add_child(here)


func _build_legend() -> void:
	var text: String = "光っているマスから次に進むマスを選ぶ" if _run.phase == RunPhase.MAP else ""
	var legend := Widgets.label(text, 13, Palette.MUTED)
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Widgets.place(legend, 0, 520, 1366, 20)
	add_child(legend)


func _build_hero_panel() -> void:
	var panel := Widgets.panel(Widgets.box(Palette.PANEL_BG, Palette.PANEL_BORDER, 1, 8, 14))
	Widgets.place(panel, 24, 580, 1318, 160)
	var column := Widgets.column(6)
	var title := Widgets.row(16)
	title.add_child(Widgets.label("%s（%s）" % [_run.hero.name, GameText.style(_run.hero.style)], 16))
	title.add_child(Widgets.label("HP %d / %d" % [_run.hp, RunState.MAX_HP], 15))
	title.add_child(Widgets.bar(_run.hp, RunState.MAX_HP, Palette.HERO_HP, 200))
	column.add_child(title)
	var deck := PackedStringArray()
	for card in _run.deck:
		deck.append(CardCatalog.get_definition(card.card).name + ("＋" if card.is_upgraded else ""))
	column.add_child(Widgets.label("デッキ　%s" % "・".join(deck), 13, Palette.MUTED))
	var bag := PackedStringArray()
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		var count: int = _run.bag.filter(func(m: PermanentMana) -> bool: return m.color == color).size()
		if count > 0:
			bag.append("%s%d" % [GameText.color(color), count])
	column.add_child(Widgets.label("袋　%s" % "・".join(bag), 13, Palette.MUTED))
	column.add_child(Widgets.label("撃破 %d" % _run.defeated, 13, Palette.MUTED))
	panel.add_child(column)
	add_child(panel)


## 戦闘以外のマスに入った後だけ、イベント画面を重ねる。次のマスを選ぶ段階では何も重ねない（戦闘のマスではこの画面を出さない）。
func _build_overlay() -> void:
	if _run.phase == RunPhase.EVENT:
		_add_event_notice()


func _open_menu() -> void:
	if _acted or _menu != null:
		return

	_menu = RunMenu.create(
		_close_menu,
		func() -> void: _act(_suspend),
		func() -> void: _act(_retire))
	add_child(_menu)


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

	var modal := Modal.with_width(420)
	modal.add_centered_label(_node_title(node), 22, Palette.GOLD)
	if not node.enemy.is_empty():
		modal.add_centered_label("敵：%s" % EnemyRoster.name_of(node.enemy), 15, Palette.TEXT)
		if EnemyCatalog.for_battle(node.enemy).is_substitute:
			modal.add_centered_label("この敵の行動は準備中のため、%sの行動で戦う" % EnemyCatalog.soot_blade_sentry.name, 12, Palette.MUTED)

	var buttons := modal.add_actions("やめる", "このマスへ進む")
	var cancel: Button = buttons["cancel"]
	var confirm: Button = buttons["confirm"]
	cancel.pressed.connect(func() -> void:
		remove_child(modal)
		modal.queue_free())
	# 二重に押されても1回だけ進む。
	confirm.pressed.connect(func() -> void:
		if _acted:
			return
		_acted = true
		cancel.disabled = true
		confirm.disabled = true
		_enter.call(node.id))
	add_child(modal)


func _add_event_notice() -> void:
	var node := _run.map.node_at(_run.current)
	var modal := Modal.with_width(420)
	modal.add_centered_label(_node_title(node), 22, Palette.GOLD)
	modal.add_centered_label("準備中", 16, Palette.MUTED)
	_add_single_action(modal, "通過する", _pass_event)
	add_child(modal)


## イベント画面に1つだけのボタンを足す。二重に押されても1回だけ呼ぶ。
func _add_single_action(modal: Modal, text: String, action: Callable) -> void:
	var button := Widgets.button(text, true)
	button.custom_minimum_size = Vector2(0, 40)
	button.pressed.connect(func() -> void:
		if _acted:
			return
		_acted = true
		button.disabled = true
		action.call())
	modal.content.add_child(button)


func _state_of(id: MapNodeId) -> NodeState:
	if _run.current != null and _run.current.equals(id):
		return NodeState.CURRENT

	if _index_of(_run.route, id) >= 0:
		return NodeState.VISITED

	if _run.choices.any(func(n: MapNode) -> bool: return n.id.equals(id)):
		return NodeState.CHOICE

	return NodeState.CLOSED if _run.is_closed(id) else NodeState.AHEAD


## 接続線の色と太さ（[Color, float]）：通った線は金、今選べる線は明るく、閉じたマスへの線は暗く。
func _line_style(from: MapNodeId, to: MapNodeId) -> Array:
	var route := _run.route
	var from_index := _index_of(route, from)
	if from_index >= 0 and from_index + 1 < route.size() and route[from_index + 1].equals(to):
		return [Palette.GOLD, 4.0]

	var from_is_current: bool = _run.current != null and _run.current.equals(from)
	if _run.is_closed(from) or _run.is_closed(to) or (from_index >= 0 and not from_is_current):
		return [_LINE_CLOSED, 2.0]

	if from_is_current and _state_of(to) == NodeState.CHOICE:
		return [Palette.GOLD_LIGHT, 3.0]
	return [_LINE_OPEN, 2.0]


static func _index_of(route: Array[MapNodeId], id: MapNodeId) -> int:
	for i in route.size():
		if route[i].equals(id):
			return i
	return -1


## マスの中心。行ごとに横へ並べ、同じ行の枝は縦に中央をそろえて並べる。
func _center(id: MapNodeId) -> Vector2:
	var lanes: int = _run.map.nodes.filter(func(n: MapNode) -> bool: return n.id.row == id.row).size()
	var lane_gap: float = 120.0 if lanes == 3 else 140.0
	var y: float = _MAP_CENTER_Y + ((id.lane - ((lanes - 1) / 2.0)) * lane_gap)
	return Vector2(_FIRST_COLUMN_X + ((id.row - 1) * _COLUMN_STEP), y)


## 移動確認・イベント画面の見出し：番号と種類（王戦は「王戦」だけ）。
static func _node_title(node: MapNode) -> String:
	if node.id.row > RunMap.LAST_ROW:
		return GameText.row(node.id.row)
	return "%s　%s" % [GameText.row(node.id.row), GameText.node_kind(node.kind)]


## マスに書く文字：番号と種類（王戦は「王戦」だけ）。
static func _node_text(node: MapNode) -> String:
	if node.id.row > RunMap.LAST_ROW:
		return GameText.row(node.id.row)
	return "%s\n%s" % [GameText.row(node.id.row), GameText.node_kind(node.kind)]
