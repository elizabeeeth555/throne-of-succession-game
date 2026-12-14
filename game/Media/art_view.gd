class_name ArtView
extends Control
## 立ち絵・カード絵の枠。素材があれば画像、なければ色の四角とラベルの仮表示。


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


## asset_id は素材のID（AssetIds）、placeholder_text は素材がないときに出す文字。
static func create(asset_id: String, placeholder_text: String) -> ArtView:
	var texture := AssetLibrary.texture(asset_id)
	if texture == null:
		return placeholder(placeholder_text)

	var view := ArtView.new()
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.add_child(image)
	return view


## 素材を持たない枠の仮表示（色の四角とラベル）。
static func placeholder(text: String) -> ArtView:
	var view := ArtView.new()
	var back := Widgets.panel(Widgets.box(Palette.PLACEHOLDER, Color("#65718080"), 1, 4))
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	var caption := Widgets.wrapped_label(text, 11, Color("#8f9ba9"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	back.add_child(caption)
	view.add_child(back)
	return view
