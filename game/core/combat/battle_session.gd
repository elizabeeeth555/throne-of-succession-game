class_name BattleSession
extends RefCounted
## 英雄と敵の戦闘1回の進め役。乱数の種から戦闘を作り、英雄の操作と敵ターンの進行を受け付けて、ターン数と戦闘ログ（log）を持つ。
## 英雄の操作は手番・決着・合法性を確かめてから戦闘に渡すので、二重に渡された操作が別の陣営や別の状態で解決されることはない。
## ログは操作の前後の状態を比べて作り、戦闘（Battle）には手を入れない。
## 再戦は新しい種で作り直す。

## 戦闘の乱数の種（符号なし64ビットのビット列）。
var seed_value: int
## 戦闘の状態。読み取りに使い、操作はこの進め役を通す。
var battle: Battle
## 英雄の自ターンの番号（1から）。敵の自ターンの間は、直前の英雄の自ターンの番号のまま。
var turn: int = 1
## 戦闘ログ（起きた順）。
var log: Array[BattleLogEntry] = []

## 英雄の手札の入れ替え規則。なければ null（本編の戦闘）。戦闘シミュレーションの回数制などが使う。
var hand_rule: HeroHandRule = null

var _strategy: EnemyStrategy
# ログへ写し終えた、戦闘の特殊マナの記録（Battle.mana_events）の件数。
var _logged_mana_events: int = 0


## 戦闘を開始し、英雄の1ターン目の開始を記録する。条件が不正なら push_error して null を返す。
## seed_value は戦闘の乱数の種。同じ種・同じ操作なら同じ経過になる。
## p_hand_rule は英雄の手札の入れ替え規則（省略すれば本編と同じ、手札は戦闘中変わらない）。
static func create(hero: CombatantSetup, enemy: CombatantSetup, strategy: EnemyStrategy, p_seed: int, p_hand_rule: HeroHandRule = null) -> BattleSession:
	if strategy == null:
		push_error("敵の行動の選び方が指定されていません。")
		return null
	var session := BattleSession.new()
	session._strategy = strategy
	session.seed_value = p_seed
	session.hand_rule = p_hand_rule
	session.battle = Battle.start(hero, enemy, DeterministicRandom.from_seed(p_seed))
	if session.battle == null:
		return null
	if p_hand_rule != null:
		p_hand_rule.on_battle_started(session.battle)
	session._add_turn_started()
	session._add_mana_events()
	return session


## 英雄がカードを使う。使ったら true。英雄の手番でない・決着後・要求が合法でないなら、何もせず false。
func try_play_hero(request: PlayRequest) -> bool:
	if not _is_hero_turn() or not battle.can_play(request):
		return false
	var side: int = battle.active_side
	var before: Snapshot = _capture()
	if not battle.play(request).is_ok():
		return false
	var plays: Array[PlayRecord] = battle.get_combatant(side).turn_record.plays
	_add_played(side, plays[plays.size() - 1], before)
	if hand_rule != null:
		hand_rule.on_hero_played(battle, request.playable)
	return true


## 英雄が自ターンを終える。pool_mana_ids はマナプールへ保存するマナのID（PoolSaveSelection.selected）。
## 終えたら true。英雄の手番でない・決着後・保存の指定が不正なら、何もせず false。
func try_end_hero_turn(pool_mana_ids: Array[int]) -> bool:
	if not _is_hero_turn() or battle.validate_end_turn(pool_mana_ids).has("error"):
		return false
	var before: Snapshot = _capture()
	var ended_side: int = before.active
	if battle.end_turn(pool_mana_ids) != "":
		return false
	if hand_rule != null:
		hand_rule.on_hero_turn_ended(battle)
	_add_turn_ended(ended_side, before)
	return true


## 敵ターンを1つ進める（EnemyTurn.step）。
## 決着後・手番が敵でない場合、敵の使用回数が上限を超えようとした場合、選び方が不正な要求・保存を返した場合は、
## 状態とログを変えずに FAILED の結果を返す。
func step_enemy() -> EnemyStepResult:
	var before: Snapshot = _capture()
	var result: EnemyStepResult = EnemyTurn.step(battle, _strategy)
	match result.kind:
		EnemyStepResult.PLAYED:
			_add_played(Side.ENEMY, result.record, before)
		EnemyStepResult.TURN_ENDED:
			_add_turn_ended(Side.ENEMY, before)
	return result


func _is_hero_turn() -> bool:
	return not battle.is_over() and battle.active_side == Side.HERO


func _add_played(side: int, record: PlayRecord, before: Snapshot) -> void:
	log.append(PlayedEntry.new(side, record.used, record.paid, record.body_damage, record.paid_colors))
	_add_mana_events()
	for trait_instance in record.triggered:
		log.append(TraitTriggeredEntry.new(side, trait_instance))
	if record.inscription != null:
		log.append(InscriptionTriggeredEntry.new(side, record.inscription))
	_add_state_changes(before)


func _add_turn_ended(side: int, before: Snapshot) -> void:
	# 自ターンを終えた陣営のプールは、自ターン中は空なので、終えた後のプールが今回保存したマナ。
	log.append(ManaSavedEntry.new(side, battle.get_combatant(side).pool.duplicate()))
	# 自ターン終了のフック（守護の誓い＋のダメージ）で決着したら、ターンは移らない。
	if not battle.is_over():
		if battle.active_side == Side.HERO:
			turn += 1
			if hand_rule != null:
				hand_rule.on_hero_turn_started(battle)
		_add_turn_started()
	# 次の自ターン開始の抽選で爆発した爆弾などは、ターン開始の記録の後に続ける。
	_add_mana_events()
	_add_state_changes(before)


# 戦闘が記録した特殊マナの出来事のうち、まだログに写していないものを写す。
func _add_mana_events() -> void:
	var events: Array[ManaEvent] = battle.mana_events
	while _logged_mana_events < events.size():
		log.append(ManaEventEntry.new(events[_logged_mana_events]))
		_logged_mana_events += 1


func _add_turn_started() -> void:
	var carried: Array[Mana] = []
	var drawn: Array[Mana] = []
	for mana in battle.active.available_mana:
		if mana.is_carried:
			carried.append(mana)
		else:
			drawn.append(mana)
	log.append(TurnStartedEntry.new(battle.active_side, turn, carried, drawn))


# 操作の前と今の状態を比べ、HP・バリアの増減、待機効果の付与と消滅、決着を記録する。
func _add_state_changes(before: Snapshot) -> void:
	for side in [Side.HERO, Side.ENEMY]:
		var was: CombatantSnapshot = before.get_side(side)
		var now: Combatant = battle.get_combatant(side)
		if was.hp != now.hp or was.barrier != now.barrier:
			log.append(VitalsChangedEntry.new(side, was.hp, now.hp, was.barrier, now.barrier))

	# 待機効果は値で比べられる値なので、同じキー・同じ値の別の効果と取り違えないよう参照で比べる。
	for side in [Side.HERO, Side.ENEMY]:
		var was_effects: Array[PendingEffect] = before.get_side(side).pending_effects
		var now_effects: Array[PendingEffect] = battle.get_combatant(side).pending_effects
		for effect in was_effects:
			if not now_effects.any(func(n: PendingEffect) -> bool: return is_same(n, effect)):
				log.append(PendingEffectRemovedEntry.new(side, effect))
		for effect in now_effects:
			if not was_effects.any(func(w: PendingEffect) -> bool: return is_same(w, effect)):
				log.append(PendingEffectAddedEntry.new(side, effect))

	if before.winner == null and battle.winner != null:
		log.append(BattleEndedEntry.new(battle.winner))


func _capture() -> Snapshot:
	return Snapshot.new(battle.active_side, battle.winner, CombatantSnapshot.of(battle.hero), CombatantSnapshot.of(battle.enemy))


## 操作の前の状態のうち、ログで比べる部分。
class Snapshot:
	var active: int
	var winner: Variant
	var hero: CombatantSnapshot
	var enemy: CombatantSnapshot

	func _init(p_active: int, p_winner: Variant, p_hero: CombatantSnapshot, p_enemy: CombatantSnapshot) -> void:
		active = p_active
		winner = p_winner
		hero = p_hero
		enemy = p_enemy

	func get_side(side: int) -> CombatantSnapshot:
		return hero if side == Side.HERO else enemy


class CombatantSnapshot:
	var hp: int
	var barrier: int
	var pending_effects: Array[PendingEffect]

	static func of(combatant: Combatant) -> CombatantSnapshot:
		var snapshot := CombatantSnapshot.new()
		snapshot.hp = combatant.hp
		snapshot.barrier = combatant.barrier
		snapshot.pending_effects = combatant.pending_effects.duplicate()
		return snapshot
