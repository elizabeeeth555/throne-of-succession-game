class_name AssetLibrary
extends RefCounted
## 素材（立ち絵・カード絵・効果音・曲）を引く1か所。画面の部品はファイルを直接指さず、ここからIDで引く。
## 未設定・ファイルなし・読み込み失敗なら null を返し、部品は仮の表示（色の四角・無音）で動く。
## 素材の有無は表示だけに効き、戦闘の進行・乱数・勝敗には関わらない（core・content は素材を参照しない）。
##
## 差し替え方：ファイルを game/assets/ の下（portraits/・cards/・se/・bgm/）に置き、
## _paths に「ID → res:// のパス」を1行足す。IDの作り方は AssetIds。

## IDから素材ファイルへの対応づけ。例：{"portrait.soot_blade_sentry": "res://assets/portraits/soot_blade_sentry.png"}
static var _paths: Dictionary = {}
static var _cache: Dictionary = {}
static var _warned: Dictionary = {}


## 画像を引く。なければ null。
static func texture(id: String) -> Texture2D:
	return _load(id) as Texture2D


## 音を引く。なければ null。
static func audio(id: String) -> AudioStream:
	return _load(id) as AudioStream


static func _load(id: String) -> Resource:
	if _cache.has(id):
		return _cache[id]

	var resource: Resource = null
	if _paths.has(id):
		var path: String = _paths[id]
		# 対応づけがあるのに読めないのは差し替えの誤りなので、仮の表示で動かしつつ1回だけ知らせる。
		if not ResourceLoader.exists(path):
			_warn_once(id, "素材 %s のファイル %s がありません。仮の表示にします。" % [id, path])
		else:
			resource = ResourceLoader.load(path)
			if resource == null:
				_warn_once(id, "素材 %s のファイル %s を読み込めませんでした。仮の表示にします。" % [id, path])

	_cache[id] = resource
	return resource


static func _warn_once(id: String, message: String) -> void:
	if not _warned.has(id):
		_warned[id] = true
		push_warning(message)
