class_name RunState
extends RefCounted
## 1回のランの状態。画面や定義オブジェクトへの参照は持たず、IDと値だけで表す（保存できる形）。
## 乱数の状態もここに持ち、抽選のたびに進めた状態を書き戻す。
## 操作（move_to・finish_battle など）は、できない状態・値のときは何も変えずに理由の文字列を返す（成功なら空文字）。

## 英雄の最大HP・初期HP。
const MAX_HP: int = 40
## 初期所持金。
const STARTING_GOLD: int = 0
## 通常戦・エリート戦の勝利後に回復するHP。
const VICTORY_HEAL: int = 2
## プレイ時間の1秒あたりの刻み（100ナノ秒単位）。
const TICKS_PER_SECOND: int = 10_000_000

# 英雄の戦闘での値（英雄の通常抽選3個、プール最大2）。
const _HERO_DRAW_COUNT: int = 3
const _HERO_MAX_POOL_SIZE: int = 2
# 初期袋の色ごとの個数（赤3青3黄3）。
const _STARTING_MANA_PER_COLOR: int = 3

var hero: Hero
var hp: int = 0
var gold: int = 0
## 戦闘デッキ（編成順。戦闘の表示順になる）。読み取り専用の写し。
var deck: Array[RunCard]:
	get:
		return _read_only(_deck)
## 控え。読み取り専用の写し。
var reserve: Array[RunCard]:
	get:
		return _read_only(_reserve)
## 恒久袋。戦闘中の袋の変化はここへ書き戻さない。読み取り専用の写し。
var bag: Array[PermanentMana]:
	get:
		return _read_only(_bag)
var inscription: Inscription
var map: RunMap
## 入ったマス（入った順）。読み取り専用の写し。
var route: Array[MapNodeId]:
	get:
		return _read_only(_route)
## 現在地。ランの開始直後（まだどのマスにも入っていない）は null。
var current: MapNodeId:
	get:
		return null if _route.is_empty() else _route[-1]
## 今選べる次のマス（現在地から接続された次のマス）。マップを選ぶ段階でなければ空。
var choices: Array[MapNode]:
	get:
		if phase != RunPhase.MAP:
			var none: Array[MapNode] = []
			return none
		return map.next_of(current)
## 今いるマスで確定した内容。ランの開始直後は null。
var current_encounter: Encounter = null
## 直前の通常戦の敵。同じ通常敵の連戦を避けるために使う。まだなければ空文字。
var last_normal_enemy: String = ""
## 撃破数（通常敵・エリート・王の合計）。
var defeated: int = 0
## ラン中のプレイ時間の累積（100ナノ秒単位の刻み）。
var play_time_ticks: int = 0
var phase: int = RunPhase.MAP
## ランの終わり方（RunOutcome）。終わっていなければ null。
var outcome: Variant = null
## 乱数の状態（次の抽選に使う）。写しで、書き換えてもランの状態は変わらない。
var random_state: RandomState:
	get:
		return RandomState.new(_random_state.s0, _random_state.s1, _random_state.s2, _random_state.s3)

var _deck: Array[RunCard] = []
var _reserve: Array[RunCard] = []
var _bag: Array[PermanentMana] = []
var _route: Array[MapNodeId] = []
var _random_state: RandomState


## ランを始める：HP40・所持金0・恒久袋は赤3青3黄3・控えは空で、初期デッキと初期刻印は kit から。
## マップはここで一度だけ生成して固定する。seed_value はランの乱数の種（符号なし64ビットのビット列）で、
## 同じ種・同じ操作なら同じ経過になる。引数が null なら push_error して null。
static func start(p_hero: Hero, kit: StarterKit, encounters: EncounterTable, seed_value: int) -> RunState:
	if p_hero == null or kit == null or encounters == null:
		push_error("英雄・初期構成・敵の候補のいずれかが指定されていません。")
		return null

	var random := DeterministicRandom.from_seed(seed_value)
	var run := RunState.new()
	run.hero = p_hero
	run.map = RunMap.generate(encounters, random)
	for i in kit.deck.size():
		run._deck.append(RunCard.new(i + 1, kit.deck[i], false))
	var next_id: int = 1
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		for i in _STARTING_MANA_PER_COLOR:
			run._bag.append(PermanentMana.new(next_id, color))
			next_id += 1
	run.hp = MAX_HP
	run.gold = STARTING_GOLD
	run.inscription = kit.inscription
	run._random_state = random.get_state()
	return run


## 保存地点の値の組が、ランの状態として成り立つかを確かめ、成り立たない理由を返す（成り立つなら空文字）。
## 保存地点（マップを選ぶ段階・戦闘の開始前）として成り立たない値の組は、壊れた保存データとして受け付けない。
static func validate_restore(
		p_hero: Hero, p_hp: int, p_gold: int, p_deck: Array[RunCard], p_reserve: Array[RunCard], p_bag: Array[PermanentMana],
		p_inscription: Inscription, p_map: RunMap, p_route: Array[MapNodeId], p_encounter: Encounter, p_last_normal_enemy: String,
		p_defeated: int, p_play_time_ticks: int, p_phase: int, p_random_state: RandomState, encounters: EncounterTable) -> String:
	if p_hp < 1 or p_hp > MAX_HP:
		return "HPが範囲外です：%d" % p_hp
	if p_gold < 0:
		return "所持金が負です：%d" % p_gold
	if p_deck.size() != StarterKit.DECK_SIZE:
		return "デッキが%d枚ではありません：%d枚" % [StarterKit.DECK_SIZE, p_deck.size()]
	var card_ids: Dictionary = {}
	for card in p_deck + p_reserve:
		if card.id <= 0 or not CardId.is_valid(card.card):
			return "カードの個体IDまたは種類IDが正しくありません。"
		card_ids[card.id] = true
	if card_ids.size() != p_deck.size() + p_reserve.size():
		return "同じ個体IDのカードがあります。"
	if p_bag.is_empty():
		return "恒久袋が空です。"
	var mana_ids: Dictionary = {}
	for mana in p_bag:
		if mana.id <= 0 or not ManaColor.is_defined(mana.color):
			return "恒久袋のマナの個体IDまたは色が正しくありません。"
		mana_ids[mana.id] = true
	if mana_ids.size() != p_bag.size():
		return "同じ個体IDのマナがあります。"
	if not InscriptionConditionId.is_valid(p_inscription.condition) or not InscriptionEffectId.is_valid(p_inscription.effect):
		return "刻印の条件または効果のIDが指定されていません。"
	if p_inscription.condition_color != null and not (p_inscription.condition_color is int and ManaColor.is_defined(p_inscription.condition_color)):
		return "刻印の色が正しくありません。"
	if p_play_time_ticks < 0:
		return "プレイ時間が負です。"
	if not p_random_state.is_valid():
		return "乱数の状態がすべて0です。"
	if p_phase != RunPhase.MAP and p_phase != RunPhase.BATTLE:
		return "保存地点ではない段階です：%d" % p_phase

	var previous: MapNodeId = null
	for id in p_route:
		var connected: bool = p_map.next_of(previous).any(func(n: MapNode) -> bool: return n.id.equals(id))
		if not connected:
			return "道順が接続されていません：%s" % id
		previous = id

	var battles: int = 0
	for id in p_route:
		if p_map.node_at(id).is_battle():
			battles += 1
	if previous == null:
		if not (p_phase == RunPhase.MAP and p_encounter == null and p_last_normal_enemy == "" and p_defeated == 0):
			return "出発前の状態が正しくありません。"
		return ""

	var node: MapNode = p_map.node_at(previous)
	if p_encounter == null or not p_encounter.node.equals(previous):
		return "今いるマスの確定内容がないか、現在地と合いません。"
	var enemy_is_valid: bool
	match node.kind:
		MapNodeKind.NORMAL_BATTLE:
			enemy_is_valid = p_encounter.enemy != "" and _is_normal_candidate(p_encounter.enemy, previous.row, encounters)
		MapNodeKind.ELITE_BATTLE, MapNodeKind.KING_BATTLE:
			enemy_is_valid = p_encounter.enemy == node.enemy
		_:
			enemy_is_valid = p_encounter.enemy == ""
	if not enemy_is_valid:
		return "マス %s の敵が正しくありません。" % previous
	var phase_fits: bool = node.is_battle() if p_phase == RunPhase.BATTLE else node.kind != MapNodeKind.KING_BATTLE
	if not phase_fits:
		return "マス %s と段階（%d）が合いません。" % [previous, p_phase]
	if p_last_normal_enemy == "" or not _is_normal_candidate(p_last_normal_enemy, 0, encounters):
		return "直前の通常戦の敵が正しくありません。"

	# マップを選ぶ段階では入った戦闘にすべて勝っている（負けたらランは終わる）。戦闘の開始前は今の戦闘がまだ数えられていない。
	if p_defeated != battles - (1 if p_phase == RunPhase.BATTLE else 0):
		return "撃破数が道順と合いません：%d" % p_defeated
	return ""


## 保存地点の値からランを戻す。値はそのまま使い、敵・イベント・抽選は引き直さない。
## 値の組がランの状態として成り立たなければ（validate_restore）、push_error して null。
## 保存データを読むときは、先に validate_restore で確かめて理由を返す。
static func restore(
		p_hero: Hero, p_hp: int, p_gold: int, p_deck: Array[RunCard], p_reserve: Array[RunCard], p_bag: Array[PermanentMana],
		p_inscription: Inscription, p_map: RunMap, p_route: Array[MapNodeId], p_encounter: Encounter, p_last_normal_enemy: String,
		p_defeated: int, p_play_time_ticks: int, p_phase: int, p_random_state: RandomState, encounters: EncounterTable) -> RunState:
	var error: String = validate_restore(p_hero, p_hp, p_gold, p_deck, p_reserve, p_bag, p_inscription, p_map, p_route, p_encounter,
		p_last_normal_enemy, p_defeated, p_play_time_ticks, p_phase, p_random_state, encounters)
	if error != "":
		push_error(error)
		return null
	var run := RunState.new()
	run.hero = p_hero
	run.hp = p_hp
	run.gold = p_gold
	run._deck = p_deck.duplicate()
	run._reserve = p_reserve.duplicate()
	run._bag = p_bag.duplicate()
	run.inscription = p_inscription
	run.map = p_map
	run._route = p_route.duplicate()
	run.current_encounter = p_encounter
	run.last_normal_enemy = p_last_normal_enemy
	run.defeated = p_defeated
	run.play_time_ticks = p_play_time_ticks
	run.phase = p_phase
	run._random_state = p_random_state
	return run


## そのマスが閉じているか：まだ入っておらず、現在地からもう入れない（選ばなかった枝のマスなど）。入ったマスは閉じていない。
## マップにない位置なら push_error して false。
func is_closed(id: MapNodeId) -> bool:
	if not map.contains(id):
		push_error("マス %s はありません。" % id)
		return false
	for entered in _route:
		if entered.equals(id):
			return false
	return not map.can_reach(current, id)


## 現在地から接続された次のマスへ入る。入った時点で、戦闘のマスは敵と戦闘の種を、それ以外のマスはイベントの種を確定して記録する。
## 通常戦の敵は、その区間の候補から直前の通常戦の敵を除いて等確率に選ぶ（01は初戦固定の敵）。
## マップを選ぶ段階でない、または現在地から進めないマスなら、何も変えずに理由を返す。成功なら空文字。
func move_to(next: MapNodeId, encounters: EncounterTable) -> String:
	if encounters == null:
		return "敵の候補が指定されていません。"
	var phase_error: String = _require_phase(RunPhase.MAP)
	if phase_error != "":
		return phase_error
	var node: MapNode = null
	for candidate in map.next_of(current):
		if candidate.id.equals(next):
			node = candidate
	if node == null:
		return "現在地から %s へは進めません。" % next

	var random := DeterministicRandom.from_state(_random_state)
	var enemy: String = node.enemy
	if node.kind == MapNodeKind.NORMAL_BATTLE:
		enemy = _choose_normal_enemy(node.id.row, encounters, random)
	var encounter_seed: int = random.next_int64()
	_random_state = random.get_state()

	_route.append(node.id)
	current_encounter = Encounter.new(node.id, enemy, encounter_seed)
	if node.kind == MapNodeKind.NORMAL_BATTLE:
		last_normal_enemy = enemy

	phase = RunPhase.BATTLE if node.is_battle() else RunPhase.EVENT
	return ""


## 今の戦闘で使う英雄の条件を作る。HPは今のHP、手札はデッキの編成順、袋は恒久袋の色（戦闘はここから新しい袋を作る）。
## resolve_card は種類ID（String）からカードの定義（CardDefinition）を引く関数（ゲームの中身のカタログ）。
## 戦闘の段階でない、または定義を引けないカードがあれば、push_error して null。
func create_hero_setup(resolve_card: Callable) -> CombatantSetup:
	if not resolve_card.is_valid():
		push_error("カードの定義を引く関数が指定されていません。")
		return null
	var phase_error: String = _require_phase(RunPhase.BATTLE)
	if phase_error != "":
		push_error(phase_error)
		return null
	var hand: Array[Playable] = []
	for card in _deck:
		var definition: CardDefinition = resolve_card.call(card.card)
		if definition == null:
			push_error("カードの定義がありません：%s" % card.card)
			return null
		hand.append(CardInstance.new(card.id, definition, card.is_upgraded))
	var colors: Array[int] = []
	for mana in _bag:
		colors.append(mana.color)
	return CombatantSetup.new(hp, hand, colors, _HERO_DRAW_COUNT, _HERO_MAX_POOL_SIZE)


## 決着した戦闘の結果を反映する。英雄の勝利なら撃破数を数え、通常戦・エリート戦ならHPを2回復（最大40）してマップへ、
## 王戦ならランを勝利で終える。英雄のHPが0ならランを敗北（敵のHPも0なら相打ち）で終える。
## デッキ・控え・恒久袋・刻印は戦闘で変えないので、反映するのはHPだけ（戦闘中の袋の改変などは持ち越さない）。
## 戦闘の段階でない、または戦闘が決着していなければ、何も変えずに理由を返す。成功なら空文字。
func finish_battle(battle: Battle) -> String:
	if battle == null:
		return "戦闘が指定されていません。"
	if not battle.is_over():
		return "戦闘が決着していません。"
	return finish_battle_hp(battle.hero.hp, battle.enemy.hp)


## 戦闘後の両陣営のHPから結果を反映する（finish_battle の本体）。エラーの扱いは finish_battle と同じ。
func finish_battle_hp(hero_hp: int, enemy_hp: int) -> String:
	var phase_error: String = _require_phase(RunPhase.BATTLE)
	if phase_error != "":
		return phase_error
	if hero_hp < 0 or hero_hp > MAX_HP or enemy_hp < 0:
		return "HPが範囲外です：英雄 %d、敵 %d" % [hero_hp, enemy_hp]
	var winner: Variant = Battle.decide_winner(hero_hp, enemy_hp)
	if winner == null:
		return "どちらのHPも残っており、戦闘が決着していません。"

	hp = hero_hp
	if winner == Side.ENEMY:
		_end(RunOutcome.MUTUAL_DEFEAT if enemy_hp == 0 else RunOutcome.DEFEAT)
		return ""

	defeated += 1
	if map.node_at(current).kind == MapNodeKind.KING_BATTLE:
		_end(RunOutcome.VICTORY)
		return ""

	hp = mini(MAX_HP, hp + VICTORY_HEAL)
	phase = RunPhase.MAP
	return ""


## 戦闘以外のマス（イベント・施設）を終えてマップへ戻る。イベントの段階でなければ、何も変えずに理由を返す。成功なら空文字。
func finish_event() -> String:
	var phase_error: String = _require_phase(RunPhase.EVENT)
	if phase_error != "":
		return phase_error
	phase = RunPhase.MAP
	return ""


## ランを自発的に終える（リタイア）。ランが終わっていれば、何も変えずに理由を返す。成功なら空文字。
func retire() -> String:
	var error: String = _require_not_ended()
	if error != "":
		return error
	_end(RunOutcome.RETIRED)
	return ""


## プレイ時間を加える（100ナノ秒単位の刻み）。数え方（開始・停止の時点）は呼び出し側が決める。
## 負の時間、またはランが終わっていれば、何も変えずに理由を返す。成功なら空文字。
func add_play_time(elapsed_ticks: int) -> String:
	if elapsed_ticks < 0:
		return "負の時間は加えられません：%d" % elapsed_ticks
	var error: String = _require_not_ended()
	if error != "":
		return error
	play_time_ticks += elapsed_ticks
	return ""


# 通常戦の敵の候補か。row が1以上ならその行の候補（01は初戦固定の敵）、0ならどこかの区間の候補。
static func _is_normal_candidate(enemy: String, row: int, encounters: EncounterTable) -> bool:
	if row == 1:
		return enemy == encounters.first_enemy
	if row > 1:
		return encounters.normal_candidates(row).has(enemy)
	return enemy == encounters.first_enemy or encounters.early.has(enemy) or encounters.middle.has(enemy) or encounters.late.has(enemy)


func _choose_normal_enemy(row: int, encounters: EncounterTable, random: RandomSource) -> String:
	if row == 1:
		return encounters.first_enemy
	var candidates: Array[String] = []
	for id in encounters.normal_candidates(row):
		if id != last_normal_enemy:
			candidates.append(id)
	return candidates[random.next_below(candidates.size())]


func _end(p_outcome: int) -> void:
	outcome = p_outcome
	phase = RunPhase.ENDED


func _require_phase(required: int) -> String:
	if phase != required:
		return "今の段階（%s）ではこの操作はできません。" % RunPhase.to_name(phase)
	return ""


func _require_not_ended() -> String:
	if phase == RunPhase.ENDED:
		return "ランは終わっています。"
	return ""


# 外へ渡す読み取り専用の写し。内部の配列を書き換えさせない。
static func _read_only(source: Array) -> Array:
	var copy: Array = source.duplicate()
	copy.make_read_only()
	return copy
