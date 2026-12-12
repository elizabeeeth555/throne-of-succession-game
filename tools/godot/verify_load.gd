# 全 .tscn を load → instantiate → add_child して、読み込めるかを検証する。
# 失敗が1件でもあれば終了コード1。エンジンが stderr に出す ERROR／SCRIPT ERROR は
# 呼び出し側の tools/verify_load.sh が拾って失敗扱いにする（GDScript からは捕まえられないため）。
# 使い方: godot --path <project> --headless -s res://... ではなく
#   godot --path <project> --headless -s <このファイルの絶対パス>
extends SceneTree

const SKIP_DIRS := [".godot", ".git", "addons", "bin", "obj"]


func _initialize() -> void:
	var scenes: Array[String] = []
	_collect("res://", scenes)
	scenes.sort()
	var failures := 0
	print("VERIFY: %d scene(s)" % scenes.size())
	for path in scenes:
		if not _check(path):
			failures += 1
	# 子の _ready 等を1フレーム回してから終了する
	await process_frame
	if scenes.is_empty():
		printerr("VERIFY FAIL: .tscn が1つも見つからない")
		failures += 1
	print("VERIFY: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if sub in SKIP_DIRS:
			continue
		_collect(dir_path.path_join(sub), out)
	for file in dir.get_files():
		if file.ends_with(".tscn"):
			out.append(dir_path.path_join(file))


func _check(path: String) -> bool:
	var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE)
	if packed == null or not (packed is PackedScene):
		printerr("VERIFY FAIL (load): " + path)
		return false
	var node: Node = (packed as PackedScene).instantiate()
	if node == null:
		printerr("VERIFY FAIL (instantiate): " + path)
		return false
	root.add_child(node)
	root.remove_child(node)
	node.free()
	print("VERIFY OK: " + path)
	return true
