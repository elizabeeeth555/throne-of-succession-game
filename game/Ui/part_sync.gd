class_name PartSync
extends RefCounted
## 繰り返し要素（手札のカード・待機効果のチップなど）の部品を、IDで既存ノードを再利用しながら並べる補助。
## 増えたIDだけ部品を作り、消えたIDだけ取り除き、残るものは作り直さずに順序だけ合わせる（画面の全消去・再構築をしない）。


## ids の順に container の子を揃える。parts は「ID → 部品」の対応で、呼び出し側が持ち続ける。
## make はIDを受け取って新しい部品を返す（Callable）。作った部品は container へ追加する。
static func sync(container: Node, parts: Dictionary, ids: Array[String], make: Callable) -> void:
	var wanted: Dictionary = {}
	for id in ids:
		wanted[id] = true

	for id in parts.keys():
		if not wanted.has(id):
			var gone: Node = parts[id]
			parts.erase(id)
			container.remove_child(gone)
			gone.queue_free()

	for i in ids.size():
		var id: String = ids[i]
		var part: Node = parts.get(id)
		if part == null:
			part = make.call(id)
			parts[id] = part
			container.add_child(part)
		container.move_child(part, i)


## 同じ値が並ぶときに、後ろへ連番を付けて一意なIDにする（先頭の出現はそのまま）。
static func unique_ids(raw: Array[String]) -> Array[String]:
	var seen: Dictionary = {}
	var result: Array[String] = []
	for value in raw:
		var count: int = seen.get(value, 0)
		seen[value] = count + 1
		result.append(value if count == 0 else "%s#%d" % [value, count])
	return result
