class_name SoundPlayer
extends Node
## 効果音と曲を鳴らす。素材が未設定なら何もしない（無音）。

var _se := AudioStreamPlayer.new()
var _bgm := AudioStreamPlayer.new()


func _ready() -> void:
	add_child(_se)
	add_child(_bgm)


func play_se(id: String) -> void:
	var stream := AssetLibrary.audio(id)
	if stream != null:
		_se.stream = stream
		_se.play()


func play_bgm(id: String) -> void:
	var stream := AssetLibrary.audio(id)
	if stream != null:
		_bgm.stream = stream
		_bgm.play()
