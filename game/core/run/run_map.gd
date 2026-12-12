class_name RunMap
extends RefCounted
## ランのマップ。ラン開始時に一度生成して固定する。13マス＋王戦で、02〜04（3枝）・06〜07（2枝）・10〜11（2枝）が分岐し、
## 分岐の中では選んだ枝を進み、分岐の終わり（4→5、7→8、11→12）で合流する。移動は現在地から接続された次のマスだけで、後戻りはない。

## 番号の付くマスの最後（王門の支度場）。
const LAST_ROW: int = 13
## 王戦のマスの行。13マスの外で、支度場から進む。
const KING_ROW: int = LAST_ROW + 1

const NORMAL_EVENTS: Array[int] = [MapNodeKind.CARD_ACQUISITION, MapNodeKind.MANA_WORKSHOP, MapNodeKind.INSCRIPTION_WORKSHOP]

# 行（01〜王戦）ごとの枝の数。generate の形と合わせる。
const LANE_COUNTS: Array[int] = [1, 3, 3, 3, 1, 2, 2, 1, 1, 2, 2, 1, 1, 1]

## すべてのマス（行→枝の順）。読み取り専用。
var nodes: Array[MapNode]

var _by_key: Dictionary = {}


static func _from_nodes(source: Array[MapNode]) -> RunMap:
	var map := RunMap.new()
	var sorted: Array[MapNode] = source.duplicate()
	sorted.sort_custom(func(a: MapNode, b: MapNode) -> bool:
		return a.id.row < b.id.row or (a.id.row == b.id.row and a.id.lane < b.id.lane))
	for node in sorted:
		map._by_key[node.id.key()] = node
	map.nodes = sorted
	map.nodes.make_read_only()
	return map


## そのマス。マップにない位置なら push_error して null。
func node_at(id: MapNodeId) -> MapNode:
	var node: MapNode = _by_key.get(id.key())
	if node == null:
		push_error("マス %s はありません。" % id)
	return node


## マップにある位置か。
func contains(id: MapNodeId) -> bool:
	return _by_key.has(id.key())


## 現在地から進める次のマス。分岐の中では同じ枝の次のマスだけ、それ以外では次の行のすべての枝（分岐の始まりなら選べる枝すべて）。
## current が null のとき（ランの開始直後でまだどのマスにも入っていない）は01へ進める。マップにない位置なら push_error して空。
func next_of(current: MapNodeId) -> Array[MapNode]:
	if current == null:
		return _row_nodes(1)
	if not contains(current):
		push_error("マス %s はありません。" % current)
		var none: Array[MapNode] = []
		return none
	if current.row == KING_ROW:
		var end: Array[MapNode] = []
		return end

	var next_row: int = current.row + 1
	var branch: int = _branch_of(current.row)
	if branch != 0 and branch == _branch_of(next_row):
		var same_lane: Array[MapNode] = [node_at(MapNodeId.new(next_row, current.lane))]
		return same_lane
	return _row_nodes(next_row)


## from から1回以上の移動で to へ入れるか。選ばなかった枝のマスや、通り過ぎた行のマスへは入れない。
## from が null のとき（ランの開始直後）は起点なし。to がマップにない位置なら push_error して false。
func can_reach(from: MapNodeId, to: MapNodeId) -> bool:
	if not contains(to):
		push_error("マス %s はありません。" % to)
		return false
	var frontier: Array[MapNode] = next_of(from)
	var seen: Dictionary = {}
	var index: int = 0
	while index < frontier.size():
		var node: MapNode = frontier[index]
		index += 1
		if node.id.equals(to):
			return true
		if not seen.has(node.id.key()):
			seen[node.id.key()] = true
			frontier.append_array(next_of(node.id))
	return false


## マップを生成する。乱数は行の昇順・枝の昇順に、抽選のあるマスごとに消費する
## （03・11＝通常イベントの種類、05・07＝通常戦か通常イベントか〈イベントならその種類〉、10＝エリートの敵）。
## 01・04・08・12が固定の通常戦なので、05・07の抽選と合わせて通過する通常戦は4〜6回になる。
static func generate(encounters: EncounterTable, random: RandomSource) -> RunMap:
	if encounters == null or random == null:
		push_error("敵の候補または乱数が指定されていません。")
		return null

	var built: Array[MapNode] = []
	var add := func(row: int, lane: int, kind: int, enemy: String = "") -> void:
		built.append(MapNode.new(MapNodeId.new(row, lane), kind, enemy))
	var normal_event := func() -> int:
		return NORMAL_EVENTS[random.next_below(NORMAL_EVENTS.size())]
	var battle_or_event := func() -> int:
		return MapNodeKind.NORMAL_BATTLE if random.next_below(2) == 0 else normal_event.call()

	add.call(1, 0, MapNodeKind.NORMAL_BATTLE)

	add.call(2, 0, MapNodeKind.CARD_ACQUISITION)
	add.call(2, 1, MapNodeKind.MANA_WORKSHOP)
	add.call(2, 2, MapNodeKind.INSCRIPTION_WORKSHOP)
	for lane in 3:
		add.call(3, lane, normal_event.call())

	for lane in 3:
		add.call(4, lane, MapNodeKind.NORMAL_BATTLE)

	add.call(5, 0, battle_or_event.call())

	add.call(6, 0, MapNodeKind.MANA_WORKSHOP)
	add.call(6, 1, MapNodeKind.INSCRIPTION_WORKSHOP)
	for lane in 2:
		add.call(7, lane, battle_or_event.call())

	add.call(8, 0, MapNodeKind.NORMAL_BATTLE)
	add.call(9, 0, MapNodeKind.MERCHANT)

	add.call(10, 0, MapNodeKind.ELITE_BATTLE, encounters.elites[random.next_below(encounters.elites.size())])
	add.call(10, 1, MapNodeKind.HEALING_SPRING)
	for lane in 2:
		add.call(11, lane, normal_event.call())

	add.call(12, 0, MapNodeKind.NORMAL_BATTLE)
	add.call(13, 0, MapNodeKind.KINGS_GATE)
	add.call(KING_ROW, 0, MapNodeKind.KING_BATTLE, encounters.king)

	return _from_nodes(built)


## 保存したマスの一覧が generate の作りうる形（行ごとの枝の数・各位置のマスの種類・敵の有無と候補）に合うかを確かめ、
## 合わない理由を返す（合うなら空文字）。
static func validate_nodes(source: Array[MapNode], encounters: EncounterTable) -> String:
	var total: int = 0
	for count in LANE_COUNTS:
		total += count
	var keys: Dictionary = {}
	for node in source:
		keys[node.id.key()] = true
	if source.size() != total or keys.size() != source.size():
		return "マスの数が合わないか、同じ位置のマスがあります。"

	for node in source:
		var row: int = node.id.row
		var lane: int = node.id.lane
		if row < 1 or row > KING_ROW or lane < 0 or lane >= LANE_COUNTS[row - 1]:
			return "マップにない位置のマスがあります：%s" % node.id
		if not MapNodeKind.is_defined(node.kind) or not _is_allowed_kind(node.id, node.kind):
			return "マス %s の種類が正しくありません：%d" % [node.id, node.kind]

		var enemy_is_valid: bool
		match node.kind:
			MapNodeKind.ELITE_BATTLE:
				enemy_is_valid = encounters.elites.has(node.enemy)
			MapNodeKind.KING_BATTLE:
				enemy_is_valid = node.enemy == encounters.king
			_:
				enemy_is_valid = node.enemy == ""
		if not enemy_is_valid:
			return "マス %s の敵が正しくありません。" % node.id
	return ""


## 保存したマスの一覧からマップを戻す。形が正しくなければ push_error して null
## （保存データを読むときは、先に validate_nodes で確かめて理由を返す）。
static func restore(source: Array[MapNode], encounters: EncounterTable) -> RunMap:
	if encounters == null:
		push_error("敵の候補が指定されていません。")
		return null
	var error: String = validate_nodes(source, encounters)
	if error != "":
		push_error(error)
		return null
	return _from_nodes(source)


# その位置に置けるマスの種類か。generate の形と合わせる。
static func _is_allowed_kind(id: MapNodeId, kind: int) -> bool:
	var is_normal_event: bool = NORMAL_EVENTS.has(kind)
	match id.row:
		1, 4, 8, 12:
			return kind == MapNodeKind.NORMAL_BATTLE
		2:
			match id.lane:
				0:
					return kind == MapNodeKind.CARD_ACQUISITION
				1:
					return kind == MapNodeKind.MANA_WORKSHOP
				2:
					return kind == MapNodeKind.INSCRIPTION_WORKSHOP
			return false
		6:
			match id.lane:
				0:
					return kind == MapNodeKind.MANA_WORKSHOP
				1:
					return kind == MapNodeKind.INSCRIPTION_WORKSHOP
			return false
		3, 11:
			return is_normal_event
		5, 7:
			return kind == MapNodeKind.NORMAL_BATTLE or is_normal_event
		9:
			return kind == MapNodeKind.MERCHANT
		10:
			match id.lane:
				0:
					return kind == MapNodeKind.ELITE_BATTLE
				1:
					return kind == MapNodeKind.HEALING_SPRING
			return false
		LAST_ROW:
			return kind == MapNodeKind.KINGS_GATE
		KING_ROW:
			return kind == MapNodeKind.KING_BATTLE
	return false


func _row_nodes(row: int) -> Array[MapNode]:
	var result: Array[MapNode] = []
	for node in nodes:
		if node.id.row == row:
			result.append(node)
	return result


# その行が属する分岐（始まりの行）。分岐していない行は0。
static func _branch_of(row: int) -> int:
	if row >= 2 and row <= 4:
		return 2
	if row >= 6 and row <= 7:
		return 6
	if row >= 10 and row <= 11:
		return 10
	return 0
