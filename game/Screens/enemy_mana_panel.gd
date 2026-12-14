class_name EnemyManaPanel
extends RefCounted
## 戦闘画面右上の敵マナ欄（M4-UI-001「右上敵マナ当ターン・持越固定領域」）。通常戦闘・王戦で共通の部品。
## 当ターンは敵の手番中だけ、その自ターンに引いたマナを引いた順に並べ、支払いに使ったものは「使用済み」の中抜きにする。
## 英雄の手番中（戦闘開始直後を含む）は「—」（敵の使えるマナは自ターン終了で消えるため）。
## 持越は角型枠で、英雄の手番中は敵のプール、敵の手番中はプールから移った使えるマナ（使った分は中抜き）を出し、空きはプール上限まで空枠で示す。
## 表示だけで、ルールの判断はせず BattleSession の状態・Combatant.turn_record・ログを読むだけにする
## （開発用パネルと同じものを読むが、手番での表示の切り替えはこの部品で決める）。
## その下に抽選順（敵の公開順列。M4-BAT-002）を「次／+1／+2／+3」の行で並べる。1行は通常抽選1回ぶんのまとまりで、
## 生成済みの個体は減光せず、次回の抽選で引く個体（通常抽選数＋確定した追加抽選の権利ぶん）だけ金枠で強調し、予約袋が未生成の末尾だけ未定（？）で示す。

const _ORB_DIAMETER: float = 18.0
const _SEQUENCE_ORB_DIAMETER: float = 15.0

## 抽選順の行数（次、+1、+2、+3）。
const SEQUENCE_ROWS: int = 4


static func create(session: BattleSession) -> PanelContainer:
	var enemy := session.battle.get_combatant(Side.ENEMY)
	# 敵ターン中に決着したら手番は敵のまま残るので、その時点の状態をそのまま出す。
	var started: TurnStartedEntry = null
	if session.battle.active_side == Side.ENEMY:
		started = last_turn_started(session, Side.ENEMY)
	var panel := Widgets.panel(Widgets.box(Color("#121a24c4"), Color("#465363"), 1, 7, 10))
	var column := Widgets.column(3)
	column.add_child(Widgets.label("敵マナ", 13, Palette.GOLD))
	var drawn: Array[Control] = []
	var carried: Array[Control] = []
	if started == null:
		carried = _pool_orbs(enemy)
	else:
		drawn = _drawn_orbs(started, enemy)
		carried = _carried_orbs(started, enemy)
	column.add_child(_line("当ターン", drawn))
	column.add_child(_line("持越", carried))
	column.add_child(Widgets.label("抽選順", 11, Palette.MUTED))
	for sequence_row in _sequence_lines(enemy):
		column.add_child(sequence_row)

	panel.add_child(column)
	return panel


## その陣営の最後の自ターン開始の記録。なければ null（開発用パネルも使う）。
static func last_turn_started(session: BattleSession, side: int) -> TurnStartedEntry:
	for i in range(session.log.size() - 1, -1, -1):
		var entry := session.log[i] as TurnStartedEntry
		if entry != null and entry.side == side:
			return entry
	return null


## 抽選順の行（次／+1／+2／+3）。通常抽選数ごとに区切り、公開順列の先頭から詰める。
## 公開順列より先は未定。次回の抽選で引く数は Combatant.next_turn_draw_count（行をまたいでもよい）。
static func _sequence_lines(enemy: Combatant) -> Array[Control]:
	var lines: Array[Control] = []
	var sequence := enemy.bag.upcoming_sequence()
	var per_row: int = enemy.draw_count
	var next_count: int = enemy.next_turn_draw_count()
	for sequence_row in SEQUENCE_ROWS:
		var orbs: Array[Control] = []
		for i in range(sequence_row * per_row, (sequence_row + 1) * per_row):
			if i < sequence.size():
				orbs.append(ManaOrb.for_upcoming(sequence[i], _SEQUENCE_ORB_DIAMETER, i < next_count))
			else:
				orbs.append(ManaOrb.undetermined(_SEQUENCE_ORB_DIAMETER, i < next_count))

		lines.append(_line("次" if sequence_row == 0 else "+%d" % sequence_row, orbs))
	return lines


## 敵の手番中の当ターン抽選分。自ターン開始で引いた順（TurnStartedEntry.drawn）のまま並べ、
## 自ターンの途中で引いたもの（使えるマナ・支払い済みのうち持ち越しでなく開始時に無いもの）を後ろに足す。
## 支払いの記録（TurnRecord.plays の PlayRecord.paid）にあるものを使用済みにする。持ち越し分は入れない。
static func _drawn_orbs(started: TurnStartedEntry, enemy: Combatant) -> Array[Control]:
	var paid := _paid(enemy)
	var sources: Array[Mana] = []
	sources.append_array(started.drawn)
	sources.append_array(enemy.available_mana.filter(func(m: Mana) -> bool: return not m.is_carried))
	sources.append_array(paid.filter(func(m: Mana) -> bool: return not m.is_carried))
	var orbs: Array[Control] = []
	for mana in _distinct(sources):
		orbs.append(_orb(mana, paid))
	return orbs


## 敵の手番中の持越。自ターン開始でプールから移った持ち越し分（TurnStartedEntry.carried）を角型枠で並べ、
## 支払いの記録にあるものは角型枠のまま使用済みにする。このときプールは空。
static func _carried_orbs(started: TurnStartedEntry, enemy: Combatant) -> Array[Control]:
	var paid := _paid(enemy)
	var sources: Array[Mana] = []
	sources.append_array(started.carried)
	sources.append_array(enemy.available_mana.filter(func(m: Mana) -> bool: return m.is_carried))
	sources.append_array(paid.filter(func(m: Mana) -> bool: return m.is_carried))
	var carried := _distinct(sources)
	var orbs: Array[Control] = []
	for mana in carried:
		orbs.append(_orb(mana, paid))
	return _with_empty_slots(orbs, carried.size(), enemy.max_pool_size)


## 英雄の手番中の持越。敵が次の自ターンへ持ち越すプールを角型枠で出す。
static func _pool_orbs(enemy: Combatant) -> Array[Control]:
	var orbs: Array[Control] = []
	for mana in enemy.pool:
		orbs.append(ManaOrb.for_mana(mana.with_carried(true), _ORB_DIAMETER))
	return _with_empty_slots(orbs, enemy.pool.size(), enemy.max_pool_size)


## この自ターンに支払ったマナ（IDで照合する）。
static func _paid(enemy: Combatant) -> Array[Mana]:
	var paid: Array[Mana] = []
	for play in enemy.turn_record.plays:
		paid.append_array(play.paid)
	return paid


## 同じIDのマナを1つにする（最初に出たものを残す）。
static func _distinct(source: Array[Mana]) -> Array[Mana]:
	var seen: Dictionary = {}
	var result: Array[Mana] = []
	for mana in source:
		if not seen.has(mana.id):
			seen[mana.id] = true
			result.append(mana)
	return result


static func _orb(mana: Mana, paid: Array[Mana]) -> Control:
	if paid.any(func(p: Mana) -> bool: return p.id == mana.id):
		return ManaOrb.for_used(mana, _ORB_DIAMETER)
	return ManaOrb.for_mana(mana, _ORB_DIAMETER)


## 玉の後ろに、プール上限までの空枠（角型枠）を足す。上限0で玉もなければ行は「—」になる。
static func _with_empty_slots(orbs: Array[Control], count: int, max_pool_size: int) -> Array[Control]:
	for i in range(count, max_pool_size):
		orbs.append(ManaOrb.empty_slot(_ORB_DIAMETER, true))
	return orbs


## 見出し（幅をそろえる）と玉の並び。玉がなければ「—」。玉が多ければ折り返す。
static func _line(title: String, orbs: Array[Control]) -> Control:
	var line := Widgets.row(6)
	var label := Widgets.label(title, 11, Palette.MUTED)
	label.custom_minimum_size = Vector2(48, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(label)

	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for orb in orbs:
		flow.add_child(orb)

	if orbs.is_empty():
		flow.add_child(Widgets.label("—", 13, Palette.MUTED))

	line.add_child(flow)
	return line
