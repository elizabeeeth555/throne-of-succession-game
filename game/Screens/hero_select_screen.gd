class_name HeroSelectScreen
extends Control
## 英雄選択（M4-RUN-001）：力・護・技の各1人の候補（立ち絵・流派・名前・初期固有カード・初期刻印）と、共通の初期構成。
## 候補と選択の決まりは core（HeroSelection）が持ち、ここは表示と入力だけを扱う。「冒険を始める」は未選択では押せず、押したら追加確認なしで確定する。

# 流派（CardStyle）→ {"card": Button, "tick": Label}
var _candidates: Dictionary = {}
var _selection: HeroSelection = null
var _on_start: Callable = Callable()
var _start: Button = null
var _acted: bool = false


## selection は候補と今の選択。on_start は「冒険を始める」を押したときに、選んだ英雄（Hero）で1回だけ呼ぶ。
static func create(selection: HeroSelection, on_start: Callable) -> HeroSelectScreen:
	if selection == null:
		push_error("英雄選択の候補が指定されていません。")
		return null
	var screen := HeroSelectScreen.new()
	screen._selection = selection
	screen._on_start = on_start
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen._build()
	return screen


func _build() -> void:
	var title := Widgets.label("英雄を選択", 26, Palette.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Widgets.place(title, 0, 18, 1366, 40)
	add_child(title)
	var rule := ColorRect.new()
	rule.color = Palette.PANEL_BORDER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Widgets.place(rule, 65, 62, 1236, 1)
	add_child(rule)

	for i in _selection.candidates.size():
		var hero: Hero = _selection.candidates[i]
		var parts := _create_candidate(hero)
		var card: Button = parts["card"]
		Widgets.place(card, 123 + i * 381, 76, 358, 560)
		card.pressed.connect(_toggle.bind(hero.style))
		_candidates[hero.style] = parts
		add_child(card)

	var common := _common_row()
	Widgets.place(common, 0, 646, 1366, 24)
	add_child(common)

	_start = Widgets.button("冒険を始める", true, 16)
	Widgets.place(_start, 568, 682, 230, 45)
	_start.pressed.connect(_on_start_pressed)
	add_child(_start)

	var hint := Widgets.label("立ち絵・名前は仮表示", 12, Palette.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Widgets.place(hint, 1100, 714, 200, 20)
	add_child(hint)
	_update_selection()


func _on_start_pressed() -> void:
	# 二重に押されても、開始は1回だけにする。
	if _selection.can_confirm() and not _acted:
		_acted = true
		_start.disabled = true
		_on_start.call(_selection.confirm())


## 候補1人のボタン。{"card": Button, "tick": Label} を返す。
func _create_candidate(hero: Hero) -> Dictionary:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE

	var portrait := ArtView.create(AssetIds.hero_portrait(hero.appearance), "（立ち絵）")
	Widgets.place(portrait, 1, 1, 356, 300)
	button.add_child(portrait)
	var school := Widgets.panel(Widgets.box(Color("#141b25e8"), Color("#68737f"), 1, 5, 4))
	Widgets.place(school, 12, 12, 0, 0)
	school.add_child(Widgets.label(" %s " % GameText.style(hero.style), 17))
	button.add_child(school)
	var tick := Widgets.label("✓", 18, Color("#18202a"))
	tick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tick.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tick_back := Widgets.panel(Widgets.box(Palette.GOLD, Palette.GOLD, 1, 14))
	Widgets.place(tick_back, 318, 12, 28, 28)
	tick_back.add_child(tick)
	button.add_child(tick_back)

	var column := Widgets.column(7)
	Widgets.place(column, 13, 306, 332, 244)
	var hero_name := Widgets.label(hero.name, 23)
	hero_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hero_name)

	var kit := HeroLoadout.kit(hero.style)
	var style_card := _style_card(kit, hero.style)
	var card_body: VBoxContainer = null
	var card_item := _item("初期固有カード")
	card_body = card_item.get_child(0)
	var line := Widgets.row(6)
	line.add_child(Widgets.label(style_card.name, 17))
	for slot in style_card.cost:
		line.add_child(ManaOrb.for_slot(slot, 14))
	card_body.add_child(line)
	card_body.add_child(Widgets.wrapped_label(PlayableText.describe(CardInstance.new(1, style_card, false)), 12))
	column.add_child(card_item)

	var seal_item := _item("初期刻印")
	var seal_body: VBoxContainer = seal_item.get_child(0)
	seal_body.add_child(Widgets.wrapped_label(InscriptionText.describe(kit.inscription), 13))
	column.add_child(seal_item)

	button.add_child(column)
	return {"card": button, "tick": tick}


## 初期デッキのうち、英雄の流派のカード（流派のカードは1枚だけ）。
static func _style_card(kit: StarterKit, style: int) -> CardDefinition:
	for id in kit.deck:
		var definition := CardCatalog.get_definition(id)
		if definition != null and definition.style == style:
			return definition
	push_error("初期デッキに流派のカードがありません：%d" % style)
	return null


## 候補の中の項目の枠（小見出しと中身）。中身の縦の並びは最初の子。
static func _item(kicker: String) -> PanelContainer:
	var panel := Widgets.panel(Widgets.box(Color("#1c2633"), Color("#424e5e"), 1, 5, 8))
	var body := Widgets.column(3)
	body.add_child(Widgets.label(kicker, 11, Palette.MUTED))
	panel.add_child(body)
	return panel


## 3人に共通の初期構成（M4-RUN-001：HP40・共通カード4枚・袋は赤3青3黄3）。
static func _common_row() -> Control:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var common := Widgets.row(16)
	common.add_child(Widgets.label("共通：HP %d" % RunState.MAX_HP, 13, Palette.MUTED))
	common.add_child(Widgets.label("基本カード 4枚", 13, Palette.MUTED))
	var bag := Widgets.row(4)
	bag.add_child(Widgets.label("マナ袋", 13, Palette.MUTED))
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		bag.add_child(ManaOrb.for_bag(color, 11, false))
		bag.add_child(Widgets.label("×3 ", 13, Palette.MUTED))
	common.add_child(bag)
	center.add_child(common)
	return center


func _toggle(style: int) -> void:
	if _acted:
		return

	_selection.toggle(style)
	_update_selection()


func _update_selection() -> void:
	for style in _candidates:
		var parts: Dictionary = _candidates[style]
		var card: Button = parts["card"]
		var tick: Label = parts["tick"]
		var selected: bool = _selection.selected != null and _selection.selected.style == style
		var normal := Widgets.box(Color("#141c27e8"), Color("#c8ad75") if selected else Color("#54606c"), 2 if selected else 1, 8)
		var hover: StyleBoxFlat = normal.duplicate()
		hover.border_color = Palette.GOLD_LIGHT
		card.add_theme_stylebox_override("normal", normal)
		card.add_theme_stylebox_override("hover", hover)
		card.add_theme_stylebox_override("pressed", hover)
		(tick.get_parent() as Control).visible = selected

	_start.disabled = not _selection.can_confirm() or _acted
