class_name BossStrategy
extends EnemyStrategy
## 汎用ボスAI。手番の自ターンについて、合法な使用（使うもの×合法な支払い〈PaymentOptions〉）を列挙し、
## 写した戦闘（Battle.fork）へ共通の状態遷移（Battle.play）で仮に使ってみて、
## 自ターンを終えた時点の状態を評価し、最も評価の高い手順の最初の使用を選ぶ。
## カード名・効果の種類で手順を決め打ちせず、評価は状態の変化（HP・バリア・保存できるマナ）だけで行う。
## 王の号令のような特性・増幅のような次のカードへの修正も、仮の実行で状態に表れた分だけ評価に入る。
##
## 非公開情報は見ない。評価に使うのは両陣営のHP・バリアと、自分の使えるマナ・印字コストだけで、英雄の手札は見ない。
## 仮の実行は戦闘の乱数を写さず固定の種の乱数で行うので、本当の次回の抽選結果も覗けない。探索は今の自ターンの中だけで、英雄の次の手番は読まない。
##
## 探索は深さ優先で、使うものの並び順→支払いの列挙順に進め、評価が同じなら先に見つけた手順（使う数の少ない手順）を選ぶ。
## 上限は仕事量（仮に使った回数 DEFAULT_MAX_TRANSITIONS・1手順で使う数 DEFAULT_MAX_DEPTH）で打ち切るので、
## 同じ状態からは環境や処理速度によらず同じ選択になる。打ち切っても、それまでに見た合法な手順か、使わずに自ターンを終えることを選ぶ。
## 状態を持たず、使うたびに今の状態から探し直す。

## 1回の選択で仮に使う回数の上限。
const DEFAULT_MAX_TRANSITIONS: int = 2048
## 1つの手順で続けて使う数の上限。
const DEFAULT_MAX_DEPTH: int = 12

# 評価の係数。攻撃優先の方針として、相手のHPを削る価値を自分のバリアより高くする。
# 相手のバリアは相手の次の自ターン開始で失効するので、削っても後に残る価値は小さい。
# 保存できるマナは次の自ターンに使えるが、今使って得られる効果よりは低くする。
const _OPPONENT_HP_WEIGHT: int = 10
const _OPPONENT_BARRIER_WEIGHT: int = 1
const _OWN_HP_WEIGHT: int = 10
const _OWN_BARRIER_WEIGHT: int = 4
const _SAVED_MANA_WEIGHT: int = 3

## 決着した状態の評価。どの決着しない状態の評価よりも大きい。
const _DECISIVE_SCORE: int = 1_000_000

## 仮の実行に使う乱数の種。戦闘の乱数とは無関係の固定値にする（非公開の未来を覗かず、同じ状態から同じ結果にするため）。
const _SIMULATION_SEED: int = 1

var _max_transitions: int
var _max_depth: int


## 探索の上限を指定できる（打ち切りの振る舞いを確かめるため）。
func _init(p_max_transitions: int = DEFAULT_MAX_TRANSITIONS, p_max_depth: int = DEFAULT_MAX_DEPTH) -> void:
	assert(p_max_transitions >= 0 and p_max_depth >= 0, "探索の上限は0以上です。")
	_max_transitions = p_max_transitions
	_max_depth = p_max_depth


func choose_next_play(battle: Battle) -> PlayRequest:
	if battle.is_over():
		return null
	var search := Search.new(battle, _max_transitions, _max_depth)
	search.run()
	return search.best_first_play


func choose_pool_saves(battle: Battle) -> Array[int]:
	if battle.is_over():
		var none: Array[int] = []
		return none
	return _choose_saves(battle.active)


# 未使用の当ターン抽選分から、プール上限まで保存する。自分の使えるものの印字コストで、その色だけが満たせる枠（色枠）の多い色から選び、
# 同じなら使えるマナの並び順で先のものを選ぶ。
static func _choose_saves(self_combatant: Combatant) -> Array[int]:
	var demand: Dictionary = {}
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		var total: int = 0
		for playable in self_combatant.playables:
			for slot in playable.cost:
				if slot != CostSlot.ANY and PlayLegality.satisfies(slot, color):
					total += 1
		demand[color] = total

	# 同じ需要の色は使えるマナの並び順のまま残す（安定な並べ替え）。
	var candidates: Array[Mana] = []
	for mana in self_combatant.available_mana:
		if not mana.is_carried:
			candidates.append(mana)
	var ordered: Array[Mana] = []
	for mana in candidates:
		var position: int = ordered.size()
		while position > 0 and demand[ordered[position - 1].color] < demand[mana.color]:
			position -= 1
		ordered.insert(position, mana)

	var ids: Array[int] = []
	for mana in ordered:
		if ids.size() >= self_combatant.max_pool_size:
			break
		ids.append(mana.id)
	return ids


## 1回の選択の探索。探索を始めたときの状態と、それまでに見つけた最善の手順を持つ。
class Search:
	var _root: Battle
	var _self_side: int
	var _max_transitions: int
	var _max_depth: int
	var _transitions: int = 0
	var _best_score: int = 0

	## 最善の手順の最初の使用。使わずに自ターンを終えるのが最善なら null。
	var best_first_play: PlayRequest = null

	func _init(root: Battle, max_transitions: int, max_depth: int) -> void:
		_root = root
		_self_side = root.active_side
		_max_transitions = max_transitions
		_max_depth = max_depth

	func run() -> void:
		# 使わずに自ターンを終える手順を最初の候補にし、これより評価が高い手順だけで置き換える。
		_best_score = _evaluate(_root)
		best_first_play = null
		_expand(_root, null, 0)

	func _expand(state: Battle, first_play: PlayRequest, depth: int) -> void:
		if state.is_over() or depth >= _max_depth:
			return
		for playable in state.active.playables:
			for option in PaymentOptions.options_for(state, playable.key):
				if _transitions >= _max_transitions:
					return
				var request := PlayRequest.new(playable.key, option.payment, null, [] as Array[int], {}, option.paid_colors)
				var next: Battle = state.fork(DeterministicRandom.from_seed(BossStrategy._SIMULATION_SEED))
				next.play(request)
				_transitions += 1

				var first: PlayRequest = first_play if first_play != null else request
				var score: int = _evaluate(next)
				if score > _best_score:
					_best_score = score
					best_first_play = first
				_expand(next, first, depth + 1)

	# この状態で自ターンを終えるとしたときの評価（探索を始めたときの状態との差）。
	func _evaluate(state: Battle) -> int:
		if state.winner != null:
			return BossStrategy._DECISIVE_SCORE if state.winner == _self_side else -BossStrategy._DECISIVE_SCORE
		var opponent_side: int = Side.other(_self_side)
		var self_combatant: Combatant = state.get_combatant(_self_side)
		var opponent: Combatant = state.get_combatant(opponent_side)
		var self_before: Combatant = _root.get_combatant(_self_side)
		var opponent_before: Combatant = _root.get_combatant(opponent_side)
		return BossStrategy._OPPONENT_HP_WEIGHT * (opponent_before.hp - opponent.hp) \
			+ BossStrategy._OPPONENT_BARRIER_WEIGHT * (opponent_before.barrier - opponent.barrier) \
			- BossStrategy._OWN_HP_WEIGHT * (self_before.hp - self_combatant.hp) \
			+ BossStrategy._OWN_BARRIER_WEIGHT * self_combatant.barrier \
			+ BossStrategy._SAVED_MANA_WEIGHT * BossStrategy._choose_saves(self_combatant).size()
