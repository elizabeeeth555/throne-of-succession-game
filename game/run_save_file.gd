class_name RunSaveFile
extends RefCounted
## ランの保存データのファイル（端末内1枠、user:// の下。M4-RUN-004）。
## 何をいつ保存するかは core（RunSave）が決め、ここは読み書きだけを行う。失敗は例外にせず、理由の文字列で返す。

const DEFAULT_PATH: String = "user://run.save"


## 読んだ結果。保存データがなければ exists が false。読めなければ error に理由が入る。
class ReadResult:
	var exists: bool = false
	var text: String = ""
	var error: String = ""


## 書き込む。書きかけで落ちても前の保存データが壊れないよう、同じフォルダの一時ファイルに書いてから、名前変更で差し替える。
## 成功なら空文字、失敗なら理由。
static func write(text: String, path: String = DEFAULT_PATH) -> String:
	var temporary: String = path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return "保存データを書き込めません（%s）" % error_string(FileAccess.get_open_error())
	file.store_string(text)
	# 書き込みの失敗は、閉じる前に確かめる（閉じると状態が分からなくなる）。
	var write_error: int = file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(temporary)
		return "保存データを書き込めません（%s）" % error_string(write_error)

	var rename_error: int = DirAccess.rename_absolute(temporary, path)
	if rename_error != OK:
		DirAccess.remove_absolute(temporary)
		return "保存データを差し替えられません（%s）" % error_string(rename_error)
	return ""


## 読む。保存データがなければ exists が false。
static func read(path: String = DEFAULT_PATH) -> ReadResult:
	var result := ReadResult.new()
	if not FileAccess.file_exists(path):
		return result
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		result.error = "保存データを読み込めません（%s）" % error_string(FileAccess.get_open_error())
		return result
	result.exists = true
	result.text = file.get_as_text()
	return result


## 削除する。保存データがなければ何もしない。成功なら空文字、失敗なら理由。
static func delete(path: String = DEFAULT_PATH) -> String:
	var error: String = ""
	for target in [path, path + ".tmp"]:
		if FileAccess.file_exists(target):
			var removed: int = DirAccess.remove_absolute(target)
			if removed != OK:
				error = "保存データを削除できません（%s）" % error_string(removed)
	return error
