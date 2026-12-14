class_name PlayDialog
extends Modal
## カードを使うときの縦型の画面（M4-UI-001）：上からカードの詳細、枠ごとの支払いの選択、キャンセル／使用。
## 選べる種類・自動で埋まる枠・選び終えたかは、支払いの選択の状態（PaymentSelection）の答えをそのまま出す。
## 選び終えるまで使用は押せない。キャンセルでは何も変えない。

var _selection: PaymentSelection = null
var _printed_cost: Array[int] = []
var _on_use: Callable = Callable()
var _on_cancel: Callable = Callable()
var _slots: VBoxContainer = null
var _use: Button = null
var _resolved: bool = false


## card は使うカード。selection はそのカードの支払いの選択（合法な支払いから作ったもの）。
## on_use は使用を押したときに、選んだ支払いの要求（PlayRequest）で1回だけ呼ぶ。on_cancel はキャンセルを押したときに1回だけ呼ぶ。
static func create(card: CardInstance, selection: PaymentSelection, on_use: Callable, on_cancel: Callable) -> PlayDialog:
	var dialog := PlayDialog.new()
	dialog._selection = selection
	dialog._printed_cost = card.cost
	dialog._on_use = on_use
	dialog._on_cancel = on_cancel
	dialog.build(430)
	dialog.content.add_child(_create_detail(card))
	dialog.add_centered_label("支払い", 12, Palette.MUTED)
	dialog._slots = Widgets.column(8)
	dialog.content.add_child(dialog._slots)
	var buttons := dialog.add_actions("キャンセル", "使用")
	var cancel: Button = buttons["cancel"]
	dialog._use = buttons["confirm"]
	cancel.pressed.connect(dialog._cancel)
	dialog._use.pressed.connect(dialog._use_pressed)
	dialog._render_slots()
	return dialog


## カードの詳細（名前・コスト・絵・効果）。全カード同じ大きさ（モックの 252×336 を参考寸法にする）。
static func _create_detail(card: CardInstance) -> Control:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var detail := Widgets.panel(Widgets.box(Color("#2d3846"), Color("#8f8061"), 1, 7, 12))
	detail.custom_minimum_size = Vector2(252, 336)
	var column := Widgets.column(6)

	var card_name := Widgets.label(card.name, 20, Color("#efe4cb"))
	card_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(card_name)

	var cost := Widgets.row(4)
	cost.alignment = BoxContainer.ALIGNMENT_CENTER
	for slot in card.cost:
		cost.add_child(ManaOrb.for_slot(slot, 18))
	cost.add_child(Widgets.label("　%s・%s" % [GameText.card_kind(card.kind), GameText.style(card.style)], 12, Palette.MUTED))
	column.add_child(cost)

	var art := ArtView.create(AssetIds.card_art(card.definition.id), "カード絵")
	art.custom_minimum_size = Vector2(0, 132)
	column.add_child(art)

	var effect := Widgets.wrapped_label(PlayableText.describe(card), 13)
	effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	effect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	effect.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(effect)

	detail.add_child(column)
	center.add_child(detail)
	return center


## 枠ごとに、出せる種類を押せる玉で並べる。選んでいる種類は金枠＋チェック。
func _render_slots() -> void:
	Widgets.clear_children(_slots)
	var slot_row := Widgets.row(18)
	slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	for slot in _selection.slot_count():
		var column := Widgets.column(4)
		var label := Widgets.label("%d枠目（%s）" % [slot + 1, GameText.slot(_printed_cost[slot])], 12, Palette.MUTED)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)

		var choices := Widgets.row(8)
		choices.alignment = BoxContainer.ALIGNMENT_CENTER
		var selected := _selection.selected_kind(slot)
		for kind in _selection.choices_for(slot):
			choices.add_child(_create_choice(slot, kind, kind.equals(selected)))

		column.add_child(choices)
		slot_row.add_child(column)

	_slots.add_child(slot_row)
	_use.disabled = not _selection.is_complete()


func _create_choice(slot: int, kind: ManaKind, selected: bool) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.flat = true
	button.tooltip_text = GameText.mana_kind(kind)
	var orb := ManaOrb.for_kind(kind, 30, selected)
	button.custom_minimum_size = orb.custom_minimum_size + Vector2(8, 8)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.add_child(orb)
	button.add_child(center)
	button.pressed.connect(_on_choice_pressed.bind(slot, kind))
	return button


func _on_choice_pressed(slot: int, kind: ManaKind) -> void:
	if _resolved:
		return

	_selection.select(slot, kind)
	_render_slots.call_deferred()


func _use_pressed() -> void:
	if _resolved or not _selection.is_complete():
		return

	_resolved = true
	_use.disabled = true
	_on_use.call(_selection.to_request())


func _cancel() -> void:
	if _resolved:
		return

	_resolved = true
	_on_cancel.call()
