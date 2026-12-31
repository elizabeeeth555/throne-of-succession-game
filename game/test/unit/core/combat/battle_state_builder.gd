extends RefCounted
## 途中の状態から戦闘を組み立てるテスト用のビルダー。袋の並びと手番の回し方で状態を作らずに、HP・バリア・手札・使えるマナなどを直接指定する。
## 手番の陣営の自ターンの途中から始まり、自ターン開始の処理（抽選など）はしない。
## マナIDは、英雄の使えるマナ（持ち越し分→当ターン抽選分）→英雄のプール→敵の使えるマナ→敵のプールの順に1から振る。

var hero: CombatantState = CombatantState.new()
var enemy: CombatantState = CombatantState.new()
var active_side: int = Side.HERO
var random: RandomSource = null


func build() -> Battle:
	var next_id: Array[int] = [1]
	var built_hero: Combatant = hero.build(next_id)
	var built_enemy: Combatant = enemy.build(next_id)
	if built_hero == null or built_enemy == null:
		return null
	var rng: RandomSource = random if random != null else load("res://test/unit/core/combat/combat_test_support.gd").ScriptedRandom.new()
	return Battle.from_state(built_hero, built_enemy, active_side, rng)


## 陣営1つの途中の状態。指定しない項目は、戦闘開始直後の相当の値（HP40・バリア0・テスト用の手札・標準の袋・抽選3・プール上限2）。
## コンストラクタに {項目名: 値} の辞書を渡して上書きする。
class CombatantState:
	var hp: int = 40
	var barrier: int = 0
	## 使えるもの（手札のカード、または固有行動）。
	var hand: Array[Playable] = []
	var draw_count: int = 3
	var max_pool_size: int = 2
	## 使えるマナのうち、当ターン抽選分の色（強化つきは BagToken のトークンで指定する）。
	var available: Array[int] = []
	## 使えるマナのうち、前の自ターンから持ち越した分の色。
	var carried: Array[int] = []
	## 次の自ターン開始を待っている保存マナの色。
	var pool: Array[int] = []
	## この自ターンに使ったもの。
	var used: Array = []
	var bag_composition: Array[int] = [
		ManaColor.RED, ManaColor.RED, ManaColor.RED,
		ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE,
		ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW,
	]
	## 袋に残っている中身。null なら補充用構成と同じ（詰め直した直後）。
	var bag_contents: Variant = null
	var reveal_bag_sequence: bool = false
	## 付いている待機効果。
	var pending_effects: Array[PendingEffect] = []
	## 陣営の特性。
	var traits: Array[CombatantTrait] = []
	## 陣営の刻印。
	var inscription: CombatInscription = null
	## 反撃値（M4-SIM-002）。
	var counter: int = 0
	## 次の自ターン開始でバリアと反撃値を半減するか（M4-SIM-002）。
	var halves_barrier: bool = false
	## 回復で超えない最大HP（0以下ならHPと同じ）。
	var max_hp: int = 0

	func _init(overrides: Dictionary = {}) -> void:
		hand = load("res://test/unit/core/combat/combat_test_support.gd").hand()
		for key in overrides:
			var value: Variant = overrides[key]
			var current: Variant = get(key)
			if current is Array and (current as Array).is_typed():
				(current as Array).assign(value)
			else:
				set(key, value)

	func build(next_id: Array[int]) -> Combatant:
		var available_mana: Array[Mana] = []
		for token in carried:
			available_mana.append(Mana.new(next_id[0], BagToken.face(token), true, BagToken.enhancement(token)))
			next_id[0] += 1
		for token in available:
			available_mana.append(Mana.new(next_id[0], BagToken.face(token), false, BagToken.enhancement(token)))
			next_id[0] += 1
		var pool_mana: Array[Mana] = []
		for token in pool:
			pool_mana.append(Mana.new(next_id[0], BagToken.face(token), false, BagToken.enhancement(token)))
			next_id[0] += 1
		var contents: Array[int] = []
		contents.assign(bag_contents if bag_contents != null else bag_composition)
		var built: Combatant = Combatant.restore(
			CombatantSetup.new(hp, hand, bag_composition, draw_count, max_pool_size, traits, reveal_bag_sequence, inscription, halves_barrier, max_hp),
			hp, barrier, available_mana, pool_mana, used, contents, pending_effects)
		if built != null:
			built.counter = counter
		return built
