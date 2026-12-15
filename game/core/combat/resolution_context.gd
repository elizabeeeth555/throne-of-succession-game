class_name ResolutionContext
extends RefCounted
## 解決の途中で状態を変えるための操作の共通部分。Battle が解決（カード・固有行動の本体、待機効果のフック）のたびに用意し、
## 効果はこれを通してだけ状態を変える。
## 有効なのは解決の間だけ。効果が保持して後で使うと、勝敗の判定を通らずに状態が変わってしまうため、解決が終わったら無効にする。
## 解決の途中で勝敗が決まったら、以降の操作は状態を変えない（勝敗が確定した時点で以降の処理をしない）。
## この2つの確認は、状態を変えるすべての操作が _try_begin_operation を通ることで1か所にまとめる。

## 操作する陣営（カード・固有行動を使う陣営、または待機効果の持ち主）。
var actor: int

var _battle: Battle
var _is_closed: bool = false


func _init(p_battle: Battle, p_actor: int) -> void:
	_battle = p_battle
	actor = p_actor


## 操作する陣営が袋から1個追加で引く。当ターン抽選と同じ扱いで、使え、保存もできる。既に勝敗が決まっていれば何もしない。
## 解決が終わった後に呼んだ場合、操作する陣営が手番でない場合は、エラーにして何もしない。
## preferred_face を指定すると、袋にその面があればその1個を引く（調律の特殊強化）。
func draw_mana(preferred_face: int = -1) -> void:
	if not _try_begin_operation():
		return
	_battle.draw_mana(actor, preferred_face)


## 解決の終了時に呼び、以後の操作を拒否する。
func close() -> void:
	_is_closed = true


## 状態を変える操作の前に必ず呼ぶ。解決が終わっていればエラーにして false、既に勝敗が決まっていれば false（何もしない）。
func _try_begin_operation() -> bool:
	if _is_closed:
		push_error("効果の解決は終わっています。")
		return false
	return not _battle.is_over()
