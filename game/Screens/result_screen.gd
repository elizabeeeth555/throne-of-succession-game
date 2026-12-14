class_name ResultScreen
extends Control
## ランの結果画面（M4-RUN-003）：結果・終了地点・英雄（名前・立ち絵・流派・終了時HP）・最終到達マス・撃破数・プレイ時間・
## 最終デッキ・控え・恒久袋・刻印を文字の一覧で出す。値は終わったランの状態（RunState）から読むだけで、戦闘内の一時変化は含まない。
## 「タイトルへ戻る」「新しいランを始める」は追加確認なしで呼ぶ。中断・再開の操作は置かない。

var _run: RunState = null
var _to_title: Callable = Callable()
var _new_run: Callable = Callable()
var _acted: bool = false


## run は終わったラン。to_title は「タイトルへ戻る」、new_run は「新しいランを始める」を押したときに呼ぶ。
## ランが終わっていない場合は、エラーにして null を返す。
static func create(run: RunState, to_title: Callable, new_run: Callable) -> ResultScreen:
	if run == null or run.outcome == null:
		push_error("ランが終わっていません。")
		return null

	var screen := ResultScreen.new()
	screen._run = run
	screen._to_title = to_title
	screen._new_run = new_run
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen._build()
	return screen


func _build() -> void:
	var outcome: int = _run.outcome
	var header := Widgets.column(2)
	Widgets.place(header, 24, 14, 400, 70)
	header.add_child(Widgets.label("THRONE OF SUCCESSION", 10, Palette.GOLD))
	header.add_child(Widgets.label("ランの結果", 25))
	add_child(header)

	var color: Color = Palette.ERROR
	if outcome == RunOutcome.VICTORY:
		color = Palette.GOLD
	elif outcome == RunOutcome.RETIRED:
		color = Palette.MUTED
	var title := Widgets.label(GameText.outcome(outcome), 40, color)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Widgets.place(title, 0, 70, 1366, 60)
	add_child(title)

	var hero := _run.hero
	var portrait := ArtView.create(AssetIds.hero_portrait(hero.appearance), "%s\n（立ち絵）" % hero.name)
	Widgets.place(portrait, 120, 160, 234, 296)
	add_child(portrait)

	var panel := Widgets.panel(Widgets.box(Palette.PANEL_BG, Palette.PANEL_BORDER, 1, 8, 18))
	Widgets.place(panel, 390, 150, 856, 470)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 10)
	for entry in _rows(outcome):
		grid.add_child(Widgets.label(entry[0], 14, Palette.MUTED))
		var text := Widgets.wrapped_label(entry[1], 15)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(text)
	panel.add_child(grid)
	add_child(panel)

	var to_title_button := Widgets.button("タイトルへ戻る", false, 16)
	Widgets.place(to_title_button, 453, 650, 220, 50)
	var new_run_button := Widgets.button("新しいランを始める", true, 16)
	Widgets.place(new_run_button, 693, 650, 220, 50)
	_add_action(to_title_button, new_run_button, _to_title)
	_add_action(new_run_button, to_title_button, _new_run)
	add_child(to_title_button)
	add_child(new_run_button)


## 一覧の行（[項目名, 値]の並び）。
func _rows(outcome: int) -> Array:
	var hero := _run.hero
	return [
		["結果", GameText.outcome(outcome)],
		["終了地点", _end_point()],
		["英雄", "%s（%s）" % [hero.name, GameText.style(hero.style)]],
		["終了時HP", "%d / %d" % [_run.hp, RunState.MAX_HP]],
		["最終到達マス", _reached_row()],
		["撃破数", "%d" % _run.defeated],
		["プレイ時間", GameText.play_time(_run.play_time_ticks)],
		["デッキ", _cards(_run.deck)],
		["控え", _cards(_run.reserve)],
		["恒久マナ袋", _bag()],
		["刻印", InscriptionText.describe(_run.inscription)],
	]


## 終了地点：マスの番号と種類（戦闘のマスなら敵の名前も）。どのマスにも入っていなければ出発前。
func _end_point() -> String:
	var current := _run.current
	if current == null:
		return "出発前"

	var node := _run.map.node_at(current)
	var place: String = GameText.node_kind(node.kind) if current.row > RunMap.LAST_ROW \
		else "%s %s" % [GameText.row(current.row), GameText.node_kind(node.kind)]
	var encounter := _run.current_encounter
	if encounter != null and not encounter.enemy.is_empty():
		return "%s（%s）" % [place, EnemyRoster.name_of(encounter.enemy)]
	return place


## 最終到達マス：マップ画面の進行と同じ「08 / 13」の形（王戦のマスは「王戦」）。
func _reached_row() -> String:
	var current := _run.current
	if current == null:
		return "出発前"
	if current.row > RunMap.LAST_ROW:
		return GameText.row(current.row)
	return "%s / %d" % [GameText.row(current.row), RunMap.LAST_ROW]


static func _cards(cards: Array[RunCard]) -> String:
	var names := PackedStringArray()
	for card in cards:
		names.append(CardCatalog.get_definition(card.card).name + ("＋" if card.is_upgraded else ""))
	return "・".join(names) if not names.is_empty() else "なし"


func _bag() -> String:
	var parts := PackedStringArray()
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		var count: int = _run.bag.filter(func(m: PermanentMana) -> bool: return m.color == color).size()
		if count > 0:
			parts.append("%s%d" % [GameText.color(color), count])
	return "・".join(parts) if not parts.is_empty() else "なし"


## 遷移のボタン。二重に押されても、もう一方と合わせて1回だけ呼ぶ。
func _add_action(button: Button, other: Button, action: Callable) -> void:
	button.pressed.connect(func() -> void:
		if _acted:
			return
		_acted = true
		button.disabled = true
		other.disabled = true
		action.call())
