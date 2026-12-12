class_name ManaBag
extends RefCounted
## 非復元で引くマナ袋。空になったら補充用構成で詰め直す。
## 既定では中身の並び順を持たず、引くたびに残りから乱数で1個選ぶ（色ごとの残量だけが意味を持つ。英雄の袋）。
## 順列を公開する袋（is_sequence_revealed。敵の袋）は、袋の構成をシャッフルした順列を先に確定させ、先頭から引く。
## 次回の通常抽選に現袋が足りなくなった時点で予約袋をシャッフル生成し、その順列も公開する（予約袋は再シャッフルしない）。

## 順列を公開する袋か（敵の袋）。英雄の袋は公開しない。
var is_sequence_revealed: bool = false

## 補充用構成（ManaColorの並び）。読み取り専用。
var refill_composition: Array[int] = []

var _contents: Array[int] = []
# 順列を公開する袋だけが使う。_contents は先頭が次に引く個体の順列、_reserve は生成済みの予約袋（未生成なら null）。
var _normal_draw_count: int = 0
var _reserve: Variant = null


## 通常の袋を作る。構成が空なら push_error して null を返す（空の構成では補充しても引けず、抽選数を満たせない）。
## contents を渡すと、その中身（空でもよい）から始める（途中の状態の袋）。
static func create(p_refill_composition: Array[int], p_contents: Variant = null) -> ManaBag:
	if p_refill_composition.is_empty():
		push_error("マナ袋の構成が空です。")
		return null
	var bag := ManaBag.new()
	bag.refill_composition = p_refill_composition.duplicate()
	bag.refill_composition.make_read_only()
	if p_contents != null:
		bag._contents.assign(p_contents)
	else:
		bag._contents.assign(p_refill_composition)
	return bag


## 順列を公開する袋を作る。補充用構成をシャッフルした順列を確定させ、次回の通常抽選に足りなければ予約袋も生成する。
## 乱数が同じ状態なら同じ順列になる。normal_draw_count は通常抽選の個数（予約袋を生成する基準）。
static func create_shuffled(p_refill_composition: Array[int], p_normal_draw_count: int, random: RandomSource) -> ManaBag:
	var bag: ManaBag = create_ordered(p_refill_composition, p_normal_draw_count, p_refill_composition)
	if bag == null:
		return null
	bag._contents.assign(_shuffled(bag.refill_composition, random))
	bag._ensure_reserve(random)
	return bag


## 順列を公開する袋を、決めた順列の中身（先頭が次に引く個体）で作る。予約袋はまだない。
static func create_ordered(p_refill_composition: Array[int], p_normal_draw_count: int, p_contents: Array[int], p_reserve: Variant = null) -> ManaBag:
	var bag: ManaBag = create(p_refill_composition, p_contents)
	if bag == null:
		return null
	bag.is_sequence_revealed = true
	bag._normal_draw_count = p_normal_draw_count
	if p_reserve != null:
		var reserve: Array[int] = []
		reserve.assign(p_reserve)
		bag._reserve = reserve
	return bag


## 補充用構成も中身も同じ別の袋を作る。
func copy() -> ManaBag:
	if is_sequence_revealed:
		return ManaBag.create_ordered(refill_composition, _normal_draw_count, _contents, _reserve)
	return ManaBag.create(refill_composition, _contents)


## これから引く順の公開順列（先頭が次に引く個体）。現袋の残りに、生成済みの予約袋が続く。
## 予約袋が未生成なら、現袋の残りだけ（その先は未定）。順列を公開しない袋は空。
func upcoming_sequence() -> Array[int]:
	var sequence: Array[int] = []
	if is_sequence_revealed:
		sequence.append_array(_contents)
		if _reserve != null:
			sequence.append_array(_reserve)
	return sequence


## 袋に残っているマナの個数。
func remaining_count() -> int:
	return _contents.size()


## 袋に残っている指定色の個数。
func count_of(color: int) -> int:
	return _contents.count(color)


## 1個引く。袋が空なら先に補充用構成で詰め直すので、残りを引き切ってから不足分を補充袋から引く順になる。
func draw(random: RandomSource) -> int:
	if is_sequence_revealed:
		return _draw_from_sequence(random)
	if _contents.is_empty():
		_contents.append_array(refill_composition)
	var index: int = random.next_below(_contents.size())
	var color: int = _contents[index]
	_contents.remove_at(index)
	return color


# 順列の先頭から1個引く。現袋が空なら生成済みの予約袋へ切り替える（予約袋がなければ補充用構成から新袋を生成する）。
# 引いた後、次回の通常抽選に現袋が足りなければ予約袋を生成する。
func _draw_from_sequence(random: RandomSource) -> int:
	if _contents.is_empty():
		if _reserve != null:
			_contents.append_array(_reserve)
			_reserve = null
		else:
			_contents.append_array(_shuffled(refill_composition, random))
	var color: int = _contents[0]
	_contents.remove_at(0)
	_ensure_reserve(random)
	return color


func _ensure_reserve(random: RandomSource) -> void:
	if _reserve == null and _contents.size() < _normal_draw_count:
		_reserve = _shuffled(refill_composition, random)


# Fisher–Yates。乱数の消費は要素数-1回（範囲が1以下のときは進まない）。
static func _shuffled(source: Array[int], random: RandomSource) -> Array[int]:
	var list: Array[int] = source.duplicate()
	for i in range(list.size() - 1, 0, -1):
		var j: int = random.next_below(i + 1)
		var swap: int = list[i]
		list[i] = list[j]
		list[j] = swap
	return list
