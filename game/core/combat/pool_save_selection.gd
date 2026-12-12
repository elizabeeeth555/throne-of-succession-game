class_name PoolSaveSelection
extends RefCounted
## 自ターンの終了時に、マナプールへ保存するマナを選ぶ状態。保存できるのは当ターンに引いたマナだけ（持ち越したマナは再保存できない）。

## 保存の候補（当ターン抽選分の未使用のマナ）。
var candidates: Array[Mana]
## 保存できる最大個数（プール上限）。
var max_count: int

var _selected: Dictionary = {}


## 戦闘が決着している場合は、エラーにして null を返す。
static func create(battle: Battle) -> PoolSaveSelection:
	if battle.is_over():
		push_error("戦闘は決着しています。")
		return null
	var selection := PoolSaveSelection.new()
	for mana in battle.active.available_mana:
		if not mana.is_carried:
			selection.candidates.append(mana)
	selection.max_count = battle.active.max_pool_size
	# 候補が上限以下なら選ぶ余地がないので全部を選んでおき、超えたら未選択から選ばせる。
	# 英雄の上限は2なので、「1〜2個なら自動選択、3個以上は初期未選択」と一致する。
	if selection.candidates.size() <= selection.max_count:
		for mana in selection.candidates:
			selection._selected[mana.id] = true
	return selection


## 選ぶ操作が必要か（候補があり、保存できる上限もある）。
func is_needed() -> bool:
	return not candidates.is_empty() and max_count > 0


## 選んでいるマナのID（候補の並び順）。
func selected() -> Array[int]:
	var result: Array[int] = []
	for mana in candidates:
		if _selected.has(mana.id):
			result.append(mana.id)
	return result


## このマナの選択を切り替える。選んでいれば外して true、未選択なら選んで true。上限まで選んでいて足せないなら false。
## 候補にないIDなら、エラーにして false。
func toggle(id: int) -> bool:
	if not candidates.any(func(m: Mana) -> bool: return m.id == id):
		push_error("ID %d のマナは保存候補にありません。" % id)
		return false
	if _selected.erase(id):
		return true
	if _selected.size() >= max_count:
		return false
	_selected[id] = true
	return true
