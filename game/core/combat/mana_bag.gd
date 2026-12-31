class_name ManaBag
extends RefCounted
## 非復元で引くマナ袋。空になったら補充用構成で詰め直す。
## 中身・補充用構成は、個体ごとのトークン（BagToken。強化のない通常のマナは ManaColor の値そのもの）の並びで、
## 爆弾・白への置き換え（爆撃・三原色）と色の変更（再編）は、同じ個体の位置を保ったまま行う（再シャッフルしない）。
## 既定では中身の並び順を持たず、引くたびに残りから乱数で1個選ぶ（色ごとの残量だけが意味を持つ。英雄の袋）。
## 順列を公開する袋（is_sequence_revealed。敵の袋）は、袋の構成をシャッフルした順列を先に確定させ、先頭から引く。
## 次回の通常抽選に現袋が足りなくなった時点で予約袋をシャッフル生成し、その順列も公開する（予約袋は再シャッフルしない）。

## 順列を公開する袋か（敵の袋）。英雄の袋は公開しない。
var is_sequence_revealed: bool = false

## 補充用構成（BagTokenの並び）。読み取り専用。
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


## 袋に残っている指定の面（赤・青・黄・白、または BagToken.BOMB）の個数。強化の有無は問わない。
func count_of(face: int) -> int:
	return _count_face(_contents, face)


## 補充用構成にある指定の面の個数。
func composition_count_of(face: int) -> int:
	return _count_face(refill_composition, face)


## 袋に残っている強化マナの個数。
func enhanced_count() -> int:
	return _contents.filter(func(t: int) -> bool: return BagToken.enhancement(t) != ManaEnhancement.NONE).size()


## 袋の中身（トークン。順列を公開する袋では先頭が次に引く個体）。読み取り専用の写し。
func tokens() -> Array[int]:
	var result: Array[int] = _contents.duplicate()
	result.make_read_only()
	return result


## 生成済みの予約袋のトークン。未生成なら空。
func reserve_tokens() -> Array[int]:
	var result: Array[int] = []
	if _reserve != null:
		result.assign(_reserve)
	return result


## 現袋と予約袋にある爆弾の個数（同時保有上限の判定に使う）。
func bomb_count() -> int:
	var count: int = _count_face(_contents, BagToken.BOMB)
	if _reserve != null:
		count += _count_face(_reserve, BagToken.BOMB)
	return count


## 現袋のうち爆弾でない個体の位置（爆撃の置き換え対象）。
func non_bomb_indexes() -> Array[int]:
	var result: Array[int] = []
	for i in _contents.size():
		if not BagToken.is_bomb(_contents[i]):
			result.append(i)
	return result


## 現袋のうち、赤・青・黄の通常のマナの個体の位置（三原色の白化の対象）。
func normal_indexes() -> Array[int]:
	var result: Array[int] = []
	for i in _contents.size():
		if BagToken.is_normal(_contents[i]):
			result.append(i)
	return result


## 爆弾を置けない理由（置き換える個体がない・同時保有の上限）。置けるなら空文字。
func bomb_placement_error() -> String:
	if bomb_count() >= BagToken.MAX_BOMBS:
		return "爆弾が同時保有の上限（%d個）に達しています。" % BagToken.MAX_BOMBS
	if non_bomb_indexes().is_empty():
		return "現在の袋に、爆弾にできるマナがありません。"
	return ""


## 現袋が空のとき、補充した後の中身（補充は乱数を使わない形で見る）。空でなければ今の中身。
## 順列を公開する袋は、予約袋が生成済みならその順列（空の袋では必ず生成済み）。
func contents_after_refill() -> Array[int]:
	if not _contents.is_empty():
		return _contents.duplicate()
	if is_sequence_revealed and _reserve != null:
		var from_reserve: Array[int] = []
		from_reserve.assign(_reserve)
		return from_reserve
	return refill_composition.duplicate()


## 現袋が空なら、先に補充する（引く前に袋を作り直す）。順列を公開する袋は予約袋へ切り替える。補充したら true。
func refill_if_empty(random: RandomSource) -> bool:
	if not _contents.is_empty():
		return false
	if is_sequence_revealed:
		if _reserve != null:
			_contents.append_array(_reserve)
			_reserve = null
		else:
			_contents.append_array(_shuffled(refill_composition, random))
		_ensure_reserve(random)
	else:
		_contents.append_array(refill_composition)
	return true


## 指定の面（赤・青・黄・白）の個体を1個引く（調律の特殊強化）。複数あれば一様ランダム。袋が空なら先に補充する。
## 袋にその面がなければ、エラーにして通常の抽選と同じに引く。順列を公開する袋では、その個体を順列から抜く。
func draw_face(face: int, random: RandomSource) -> int:
	refill_if_empty(random)
	var indexes: Array[int] = []
	for i in _contents.size():
		if BagToken.face(_contents[i]) == face:
			indexes.append(i)
	if indexes.is_empty():
		push_error("袋に指定の面がありません：%d" % face)
		return draw(random)
	var index: int = indexes[random.next_below(indexes.size())]
	var token: int = _contents[index]
	_contents.remove_at(index)
	if is_sequence_revealed:
		_ensure_reserve(random)
	return token


## 現袋のこの位置の個体を置き換える（位置は保つ）。範囲外ならエラーにして false。
func replace_at(index: int, token: int) -> bool:
	if index < 0 or index >= _contents.size():
		push_error("袋の位置が範囲外です：%d" % index)
		return false
	_contents[index] = token
	return true


## 補充用構成の、この個体に対応する1個を置き換える。同じトークンを優先し、なければ置き換え前のマナ（BagToken.base）が同じ個体。
## 対応する個体がなければ false。
func replace_in_composition(match_token: int, token: int) -> bool:
	var index: int = _find_corresponding(refill_composition, match_token)
	if index < 0:
		return false
	var updated: Array[int] = refill_composition.duplicate()
	updated[index] = token
	updated.make_read_only()
	refill_composition = updated
	return true


## 生成済みの予約袋の、この個体に対応する1個を置き換える（位置は保つ）。予約袋がない・対応する個体がなければ false。
func replace_in_reserve(match_token: int, token: int) -> bool:
	if _reserve == null:
		return false
	var index: int = _find_corresponding(_reserve, match_token)
	if index < 0:
		return false
	_reserve[index] = token
	return true


## 現袋の個体を一様ランダムに1個破壊する（粉砕）。補充用構成と生成済みの予約袋の対応する1個も取り除き、この戦闘の補充にも反映する。
## 現袋が空、または補充用構成が通常抽選の個数以下なら（袋が抽選を満たせなくなるので）何もせず -1。破壊したらその個体のトークン。
func destroy_random(random: RandomSource) -> int:
	if _contents.is_empty() or refill_composition.size() <= maxi(_normal_draw_count, 1):
		return -1
	var index: int = random.next_below(_contents.size())
	var token: int = _contents[index]
	_contents.remove_at(index)
	var composition_index: int = _find_corresponding(refill_composition, token)
	if composition_index >= 0:
		var updated: Array[int] = refill_composition.duplicate()
		updated.remove_at(composition_index)
		updated.make_read_only()
		refill_composition = updated
	if _reserve != null:
		var reserve_index: int = _find_corresponding(_reserve, token)
		if reserve_index >= 0:
			_reserve.remove_at(reserve_index)
	return token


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


static func _count_face(source: Array[int], face: int) -> int:
	return source.filter(func(t: int) -> bool: return BagToken.face(t) == face).size()


# 同じトークンの位置を、なければ置き換え前のマナが同じ個体の位置を返す。なければ -1。
static func _find_corresponding(source: Array[int], match_token: int) -> int:
	var exact: int = source.find(match_token)
	if exact >= 0:
		return exact
	var wanted: int = BagToken.base(match_token)
	for i in source.size():
		if BagToken.base(source[i]) == wanted:
			return i
	return -1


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
