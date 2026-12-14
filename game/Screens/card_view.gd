class_name CardView
extends Button
## 手札のカード1枚：名前・コスト・種類・絵・効果、使用済みか、使えるか。押せるのは使えるときだけ。


## card は表示するカード。is_used はこの自ターンに使用済みか。
## is_playable は今使えるか（合法な支払いがあり、入力を受け付けている）。
static func create(card: CardInstance, is_used: bool, is_playable: bool) -> CardView:
	var view := CardView.new()
	view.focus_mode = Control.FOCUS_NONE
	view.disabled = not is_playable
	var frame := Palette.frame(card.kind)
	var normal := Widgets.box(Color("#1f2a38"), frame, 1, 5)
	var hover := Widgets.box(Color("#263140"), Palette.GOLD_LIGHT, 2, 5)
	view.add_theme_stylebox_override("normal", normal)
	view.add_theme_stylebox_override("hover", hover)
	view.add_theme_stylebox_override("pressed", hover)
	view.add_theme_stylebox_override("disabled", normal)
	# 使用済み・使えないカードは薄くする（モックの used・unavailable）。
	if not is_playable:
		view.modulate = Color(1, 1, 1, 0.45)

	var column := Widgets.column(5)
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 8
	column.offset_top = 7
	column.offset_right = -8
	column.offset_bottom = -7

	var card_name := Widgets.label(card.name, 14)
	card_name.clip_text = true
	column.add_child(card_name)

	var cost := Widgets.row(4)
	for slot in card.cost:
		cost.add_child(ManaOrb.for_slot(slot, 16))

	cost.add_child(Widgets.label(GameText.card_kind(card.kind), 11, Palette.MUTED))
	column.add_child(cost)

	var art := ArtView.create(AssetIds.card_art(card.definition.id), "カード絵")
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(art)

	var effect := Widgets.wrapped_label(PlayableText.describe(card), 11)
	effect.custom_minimum_size = Vector2(0, 30)
	column.add_child(effect)

	if is_used:
		column.add_child(Widgets.label("使用済み", 11, Palette.MUTED))

	view.add_child(column)
	return view
