class_name Widgets
extends RefCounted
## 画面の部品をコードで組み立てるための小さな補助。


static func label(text: String, font_size: int = 14, color: Color = Palette.TEXT) -> Label:
	var result := Label.new()
	result.text = text
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	return result


## 幅に合わせて折り返すラベル。
static func wrapped_label(text: String, font_size: int = 14, color: Color = Palette.TEXT) -> Label:
	var result := label(text, font_size, color)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return result


static func box(background: Color, border: Color, border_width: int = 1, radius: int = 5, margin: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style


## 背景と枠を持つ入れ物。
static func panel(style: StyleBox) -> PanelContainer:
	var result := PanelContainer.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_stylebox_override("panel", style)
	return result


static func button(text: String, primary: bool = false, font_size: int = 15) -> Button:
	var result := Button.new()
	result.text = text
	result.focus_mode = Control.FOCUS_NONE
	var normal: StyleBoxFlat = box(Palette.PRIMARY_BG, Palette.DIALOG_BORDER) if primary else box(Palette.BUTTON_BG, Palette.BUTTON_BORDER)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.border_color = Palette.GOLD_LIGHT
	var disabled: StyleBoxFlat = normal.duplicate()
	disabled.bg_color = Color(normal.bg_color, 0.4)
	disabled.border_color = Color(normal.border_color, 0.4)
	result.add_theme_stylebox_override("normal", normal)
	result.add_theme_stylebox_override("hover", hover)
	result.add_theme_stylebox_override("pressed", hover)
	result.add_theme_stylebox_override("disabled", disabled)
	var text_color: Color = Palette.PRIMARY_TEXT if primary else Palette.TEXT
	result.add_theme_color_override("font_color", text_color)
	result.add_theme_color_override("font_hover_color", text_color)
	result.add_theme_color_override("font_disabled_color", Color(Palette.MUTED, 0.6))
	result.add_theme_font_size_override("font_size", font_size)
	return result


static func row(separation: int = 5) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_constant_override("separation", separation)
	return result


static func column(separation: int = 5) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_constant_override("separation", separation)
	return result


## 子をすべて取り除いて解放する。
static func clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
