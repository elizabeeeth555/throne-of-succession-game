extends GutTest
## ルール（core）はゲームエンジンのシーンツリーから独立させる方針（GDSCRIPT_CONVENTIONS §2）。
## 誤ってノード・シーン・入力・画面に依存したらここで落とす。

const ROOT: String = "res://core"
## これらを継承するスクリプトはシーンツリーに属するので、coreに置かない。
const NODE_BASES: Array[String] = ["Node", "Node2D", "Node3D", "Control", "CanvasItem", "CanvasLayer", "Window", "SceneTree", "Viewport"]
## これらを書いたスクリプトはシーンツリー・入力・画面・ゲームの中身に依存している。
const FORBIDDEN_TEXT: Array[String] = ["get_tree(", "get_node(", "Input.", "InputEvent", "res://Screens", "res://content", "res://Main", ".tscn"]


func _scripts(directory: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(directory):
		if file.ends_with(".gd"):
			found.append(directory + "/" + file)
	for sub in DirAccess.get_directories_at(directory):
		found.append_array(_scripts(directory + "/" + sub))
	return found


func test_core_scripts_are_found() -> void:
	assert_true(_scripts(ROOT).size() > 50)


func test_core_scripts_do_not_extend_scene_tree_classes_or_depend_on_the_scene_tree_input_screens_or_content() -> void:
	for path in _scripts(ROOT):
		var text: String = FileAccess.get_file_as_string(path)
		for line in text.split("\n"):
			if line.begins_with("extends "):
				assert_false(NODE_BASES.has(line.substr(8).strip_edges()), "%s がシーンツリーのクラスを継承している：%s" % [path, line])
		for word in FORBIDDEN_TEXT:
			assert_false(text.contains(word), "%s が %s を使っている" % [path, word])
