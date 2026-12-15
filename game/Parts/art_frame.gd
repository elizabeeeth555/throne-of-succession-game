class_name ArtFrame
extends Control
## 立ち絵・カード絵の枠。素材があれば画像、なければ色の四角とラベルの仮表示。見た目と配置は ArtFrame.tscn と Theme、ここは表示の切り替えだけ。

@onready var _placeholder: Control = %PlaceholderPanel
@onready var _placeholder_label: Label = %PlaceholderLabel
@onready var _image: TextureRect = %ImageRect

## 素材がないときに出す文字（シーンの初期値。show_art で変えられる）。
@export var placeholder_text: String = ""


func _ready() -> void:
	_placeholder_label.text = placeholder_text


## asset_id は素材のID（AssetIds）、text は素材がないときに出す文字。
func show_art(asset_id: String, text: String) -> void:
	placeholder_text = text
	_placeholder_label.text = text
	var texture := AssetLibrary.texture(asset_id)
	_image.texture = texture
	_image.visible = texture != null
	_placeholder.visible = texture == null
