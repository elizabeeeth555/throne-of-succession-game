class_name PendingEffectChips
extends RefCounted
## 待機効果のアイコン（小さなチップ）の並び。HPバーの下に置く（M4-UI-001）。
## 1つの効果につき1チップで、ホバーのツールチップに効果の名前（PendingEffectText.describe）を出す。
## 幅に収まらないときは折り返す。効果がなければ空の入れ物（見えない）を返す。

const _CHIP_SIZE: float = 22.0


static func create(effects: Array[PendingEffect]) -> Control:
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for effect in effects:
		flow.add_child(_chip(effect))
	return flow


static func _chip(effect: PendingEffect) -> Control:
	var look := _look(effect)
	var color: Color = look["color"]
	var chip := Widgets.panel(Widgets.box(Color(color, 0.22), color, 1, 11))
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.custom_minimum_size = Vector2(_CHIP_SIZE, _CHIP_SIZE)
	chip.tooltip_text = _describe(effect)
	var symbol := Widgets.label(look["symbol"], 12, color)
	symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(symbol)
	return chip


static func _describe(effect: PendingEffect) -> String:
	var text: String = PendingEffectText.describe(effect)
	return text if not text.is_empty() else "待機効果"


## チップの1文字の記号と色。知らない種類は「？」にして、表示が止まらないようにする。
static func _look(effect: PendingEffect) -> Dictionary:
	if effect is BasicSupportPending:
		return {"symbol": "補", "color": Palette.GOLD}
	if effect is AmplifyPending:
		return {"symbol": "増", "color": Palette.of_color(ManaColor.RED)}
	if effect is ParryWatchPending:
		return {"symbol": "受", "color": Palette.BARRIER_TEXT}
	if effect is ParryExtraDrawPending:
		return {"symbol": "抽", "color": Palette.of_color(ManaColor.YELLOW)}
	return {"symbol": "？", "color": Palette.MUTED}
