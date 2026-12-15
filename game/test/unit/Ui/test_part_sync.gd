extends GutTest
## 繰り返し要素の部品の同期（PartSync）と玉の同期（ManaOrb.sync）。IDで既存ノードを使い回し、増減と順序だけを合わせる。

var _made: Array[String] = []


func _make(id: String) -> Node:
	_made.append(id)
	var node := Control.new()
	node.name = id
	return node


func test_sync_creates_only_new_ids_and_reuses_existing() -> void:
	var container := Control.new()
	add_child_autofree(container)
	var parts: Dictionary = {}
	_made.clear()
	PartSync.sync(container, parts, ["a", "b"], _make)
	var a: Node = parts["a"]
	var b: Node = parts["b"]
	PartSync.sync(container, parts, ["a", "b", "c"], _make)
	assert_eq(_made, ["a", "b", "c"], "既にあるIDは作り直さない")
	assert_same(parts["a"], a)
	assert_same(parts["b"], b)
	assert_eq(container.get_child_count(), 3)


func test_sync_removes_missing_ids_and_follows_the_order() -> void:
	var container := Control.new()
	add_child_autofree(container)
	var parts: Dictionary = {}
	PartSync.sync(container, parts, ["a", "b", "c"], _make)
	var c: Node = parts["c"]
	var a: Node = parts["a"]
	PartSync.sync(container, parts, ["c", "a"], _make)
	assert_eq(container.get_children(), [c, a])
	assert_false(parts.has("b"))


func test_unique_ids_suffixes_duplicates_only() -> void:
	assert_eq(PartSync.unique_ids(["x", "y", "x", "x"]), ["x", "y", "x#1", "x#2"])


func test_orb_sync_reuses_orbs_and_ignores_other_children() -> void:
	var container := HBoxContainer.new()
	var label := Label.new()
	container.add_child(label)
	add_child_autofree(container)
	var configured: Array[int] = []
	var configure := func(_orb: ManaOrb, i: int) -> void: configured.append(i)
	ManaOrb.sync(container, 2, configure)
	var first: Node = container.get_child(1)
	ManaOrb.sync(container, 3, configure)
	assert_same(container.get_child(1), first, "既にある玉は使い回す")
	assert_eq(container.get_child_count(), 4, "ラベル＋玉3つ")
	ManaOrb.sync(container, 1, configure)
	await get_tree().process_frame
	assert_eq(container.get_child_count(), 2)
	assert_same(container.get_child(0), label)
	assert_eq(configured, [0, 1, 0, 1, 2, 0])
