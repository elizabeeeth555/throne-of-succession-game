extends RefCounted
## 戦闘の共通土台（支払い・合法性・ターン・バリアとHP・プール）を確かめるための最小限のテスト用カードと補助。
## カタログの数値の調整に引きずられないよう、名前は性質（コストと効果）で付け、値はテストの中だけで決める。
## 種類・流派は共通土台の結果に影響しない。

const HP: int = 40
## テスト用の陣営の手札の枚数（英雄と同じ値）。
const HAND_SIZE: int = 5
## テスト用の陣営の抽選数（英雄と同じ値）。
const DRAW_COUNT: int = 3
## テスト用の陣営のプール上限（英雄と同じ値）。
const MAX_POOL_SIZE: int = 2

const STANDARD_BAG: Array[int] = [
	ManaColor.RED, ManaColor.RED, ManaColor.RED,
	ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE,
	ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW,
]

static var red1_damage6_definition: CardDefinition = _define("test_red1_damage6", "赤1・6ダメージ", CardKind.ATTACK, [CostSlot.RED], 6, 0)
static var red2_damage14_definition: CardDefinition = _define("test_red2_damage14", "赤2・14ダメージ", CardKind.ATTACK, [CostSlot.RED, CostSlot.RED], 14, 0)
static var blue1_barrier6_definition: CardDefinition = _define("test_blue1_barrier6", "青1・バリア6", CardKind.DEFENSE, [CostSlot.BLUE], 0, 6)
## 黄枠と任意枠の支払いを確かめるための効果なしカード。
static var yellow_any_no_effect_definition: CardDefinition = _define("test_yellow_any_no_effect", "黄＋任意・効果なし", CardKind.SUPPORT, [CostSlot.YELLOW, CostSlot.ANY], 0, 0)

static var red1_damage6: CardInstance = CardInstance.new(1, red1_damage6_definition, false)
static var red2_damage14: CardInstance = CardInstance.new(2, red2_damage14_definition, false)
static var blue1_barrier6: CardInstance = CardInstance.new(3, blue1_barrier6_definition, false)
static var yellow_any_no_effect: CardInstance = CardInstance.new(4, yellow_any_no_effect_definition, false)
## 同じ定義の2枚目（別の個体）。
static var second_blue1_barrier6: CardInstance = CardInstance.new(5, blue1_barrier6_definition, false)


static func hand() -> Array[Playable]:
	return [red1_damage6, red2_damage14, blue1_barrier6, yellow_any_no_effect, second_blue1_barrier6]


static func _define(id: String, card_name: String, kind: int, cost: Array[int], damage: int, barrier: int) -> CardDefinition:
	return CardDefinition.create(id, card_name, kind, CardStyle.COMMON, cost, DamageAndBarrierEffect.new(damage, barrier))


## テスト用カードの効果：決めた値の直接・通常のダメージを与え、バリアを得る。固有の選択も、固有の合法性の条件も持たない。
## カタログの効果（content）から切り離し、共通土台のテストが効果の実装の変更に引きずられないようにする。
class DamageAndBarrierEffect extends CardEffect:
	var _damage: int
	var _barrier: int

	func _init(damage: int, barrier: int) -> void:
		_damage = damage
		_barrier = barrier

	func find_error(usage: Usage) -> String:
		return "" if usage.choice == null else "選択を受け付けません。"

	func resolve(_usage: Usage, context: EffectContext) -> void:
		context.deal_damage(_damage, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
		context.gain_barrier(_barrier)


## 解決の中身をテストごとに決める効果。固有の選択も、固有の合法性の条件も持たない。
class ActionEffect extends CardEffect:
	var _resolve: Callable

	func _init(resolve_action: Callable) -> void:
		_resolve = resolve_action

	func resolve(_usage: Usage, context: EffectContext) -> void:
		_resolve.call(context)


## 決めた順に値を返す乱数。用意した値を使い切った後は常に0（袋の残りの先頭）を返す。
class ScriptedRandom extends RandomSource:
	var _values: Array[int]
	var _next: int = 0
	## next_below が呼ばれた回数。
	var calls: int = 0
	## 直前の呼び出しで渡された上限（袋の残数）。
	var last_max_value: int = 0

	func _init(values: Array[int] = []) -> void:
		_values = values

	func next_below(max_value: int) -> int:
		calls += 1
		last_max_value = max_value
		if _next < _values.size():
			_next += 1
			return _values[_next - 1]
		return 0


static func setup(bag: Array[int] = [], hp: int = HP) -> CombatantSetup:
	var composition: Array[int] = bag if not bag.is_empty() else STANDARD_BAG
	return CombatantSetup.new(hp, hand(), composition, DRAW_COUNT, MAX_POOL_SIZE)


## 乱数が常に0を返すとき、袋は構成の先頭から順に引かれる。各陣営の袋の並びで引くマナを固定する。
static func create(hero_bag: Array[int] = [], enemy_bag: Array[int] = [], hero_hp: int = HP, enemy_hp: int = HP, random: RandomSource = null) -> Battle:
	return Battle.start(setup(hero_bag, hero_hp), setup(enemy_bag, enemy_hp), random if random != null else ScriptedRandom.new())


## 英雄が赤1で effect のカードを使える状態の戦闘を組み立てる（英雄の手番の途中、使えるマナは赤1個）。
## {battle, card} を返す。
static func create_with_effect(effect: CardEffect, enemy: Variant = null, random: RandomSource = null) -> Dictionary:
	var definition: CardDefinition = CardDefinition.create("test_red1_scripted", "赤1・テストごとの効果", CardKind.ATTACK, CardStyle.COMMON, [CostSlot.RED], effect)
	var card := CardInstance.new(10, definition, false)
	var hand_cards: Array[Playable] = [red1_damage6, red2_damage14, blue1_barrier6, yellow_any_no_effect, card]
	var builder := BuilderScript.new()
	builder.hero = BuilderScript.CombatantState.new({"hand": hand_cards, "available": [ManaColor.RED]})
	builder.enemy = enemy if enemy != null else BuilderScript.CombatantState.new()
	builder.random = random if random != null else ScriptedRandom.new()
	return {"battle": builder.build(), "card": card}


## create_with_effect のカードを、使えるマナの赤1個で使う。
static func play_scripted(battle: Battle, card: CardInstance) -> PlayOutcome:
	return battle.play(PlayRequest.new(card.id, ids(battle, [ManaColor.RED])))


## 手番の陣営の使えるマナから、指定色の未使用個体を前から順に選ぶ。
## 強化つきのトークン（BagToken。強化のない色の値より大きい）を渡すと、その色・強化に合うものを選ぶ。
static func ids(battle: Battle, colors: Array) -> Array[int]:
	var remaining: Array[Mana] = battle.active.available_mana.duplicate()
	var result: Array[int] = []
	for color in colors:
		for i in remaining.size():
			if remaining[i].color == BagToken.face(color) and (color < 8 or remaining[i].enhancement == BagToken.enhancement(color)):
				result.append(remaining[i].id)
				remaining.remove_at(i)
				break
	return result


## 相手に何もさせずに手番を1周させ、元の陣営の自ターンに戻す。
static func pass_round(battle: Battle) -> void:
	battle.end_turn([])
	battle.end_turn([])


## マナのリストの色の並び。
static func colors_of(mana_list: Array) -> Array:
	return mana_list.map(func(m: Mana) -> int: return m.color)


## マナのリストのIDの並び。
static func ids_of(mana_list: Array) -> Array:
	return mana_list.map(func(m: Mana) -> int: return m.id)


## 状態が変わっていないことを比べるための文字列表現。
static func snapshot(battle: Battle) -> String:
	return " | ".join([
		"手番=%d" % battle.active_side,
		"勝者=%s" % str(battle.winner),
		_describe(battle.hero),
		_describe(battle.enemy),
	])


static func _describe(c: Combatant) -> String:
	var used: Array = c.playables.map(func(p: Playable) -> bool: return c.is_used(p.key))
	var bag: Array = [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW].map(func(color: int) -> int: return c.bag.count_of(color))
	var history: Array = c.turn_record.plays.map(func(p: PlayRecord) -> String:
		return "%s[%s]{%s}" % [p.used.key, "/".join(ids_of(p.paid)), "/".join(p.body_damage.map(func(d: DamageResult) -> String: return str(d)))])
	return ";".join([
		"HP=%d" % c.hp,
		"B=%d" % c.barrier,
		"使用=%s" % str(used),
		"使える=%s" % str(c.available_mana.map(func(m: Mana) -> String: return str(m))),
		"プール=%s" % str(c.pool.map(func(m: Mana) -> String: return str(m))),
		"袋=%s" % str(bag),
		"履歴=%s" % ",".join(history),
	])


const BuilderScript = preload("res://test/unit/core/combat/battle_state_builder.gd")


## 使えるマナから、コストの色枠を先に満たす支払い（印字コストの順に並べたマナID）を探す。なければ空の配列。
## コストが空のものは空の配列を返すので、見つかったかは found で区別する。
static func find_payment(available: Array[Mana], cost: Array[int]) -> Dictionary:
	var remaining: Array[Mana] = available.duplicate()
	var ids: Array[int] = []
	ids.resize(cost.size())
	# 色枠を先に、任意枠を後に割り当てる。
	var order: Array[int] = []
	for i in cost.size():
		if cost[i] != CostSlot.ANY:
			order.append(i)
	for i in cost.size():
		if cost[i] == CostSlot.ANY:
			order.append(i)
	for i in order:
		var found: Mana = null
		for mana in remaining:
			if cost[i] == CostSlot.ANY or mana.color == cost[i]:
				found = mana
				break
		if found == null:
			return {"found": false, "ids": ids}
		remaining.erase(found)
		ids[i] = found.id
	return {"found": true, "ids": ids}


## 手番の陣営が使える最初のカードを、色枠を先に満たす支払いで使う。使えたら true。
static func try_play_first_playable(battle: Battle) -> bool:
	for card in battle.active.playables:
		if battle.active.is_used(card.key):
			continue
		var payment: Dictionary = find_payment(battle.active.available_mana, card.cost)
		if payment["found"]:
			var request := PlayRequest.new(card.key, payment["ids"])
			if battle.can_play(request):
				battle.play(request)
				return true
	return false
