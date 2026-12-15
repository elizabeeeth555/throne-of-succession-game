class_name TurnRecord
extends RefCounted
## 直近の自ターンの履歴（使ったものの記録と、得たバリアの合計）。陣営が持ち、次の自ターン開始で消す。
## 外からは読み取りだけで、更新は Battle の操作を通して行う。

## 使ったものの記録（使った順）。読み取り専用の写しで、書き換えても履歴は変わらない。
var plays: Array[PlayRecord]:
	get:
		var copy: Array[PlayRecord] = _plays.duplicate()
		copy.make_read_only()
		return copy
## この自ターンに得たバリアの合計。
var barrier_gained: int = 0

var _plays: Array[PlayRecord] = []


func add_play(used: Playable, paid: Array[Mana], paid_colors: Array[int] = []) -> void:
	_plays.append(PlayRecord.new(used, paid, [], [], paid_colors))


## この自ターンに（今の使用より前に）払った色に、この色が含まれるか（三原色の条件）。履歴は実際に払った色で判定する（白は指定した色）。
func has_paid_color(color: int) -> bool:
	for play in _plays:
		if play.paid_colors.has(color):
			return true
	return false


## 直近の使用の記録に、本体の直接ダメージの結果を足す。使用がなければエラーにして何もしない。
func add_body_damage(result: DamageResult) -> void:
	if _plays.is_empty():
		push_error("本体のダメージを記録する使用がありません。")
		return
	_plays[_plays.size() - 1] = _plays[_plays.size() - 1].with_body_damage(result)


## 直近の使用の記録に、誘発した特性を足す。使用がなければエラーにして何もしない。
func add_triggered_trait(trait_instance: CombatantTrait) -> void:
	if _plays.is_empty():
		push_error("誘発を記録する使用がありません。")
		return
	_plays[_plays.size() - 1] = _plays[_plays.size() - 1].with_triggered(trait_instance)


func add_barrier_gained(amount: int) -> void:
	if amount < 0:
		push_error("バリアの量が負です：%d" % amount)
		return
	barrier_gained += amount


func clear() -> void:
	_plays.clear()
	barrier_gained = 0


## 履歴をそのまま写した別の履歴を作る。記録は書き換えない値なので共有する。
func copy() -> TurnRecord:
	var result := TurnRecord.new()
	result.barrier_gained = barrier_gained
	result._plays = _plays.duplicate()
	return result
