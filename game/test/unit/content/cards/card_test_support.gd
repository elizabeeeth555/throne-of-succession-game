extends RefCounted
## カタログのカードを途中の状態の戦闘で使うテストの補助。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const Builder = preload("res://test/unit/core/combat/battle_state_builder.gd")


## カタログの定義から個体を作る。
static func instance(id: int, definition: CardDefinition, upgraded: bool = false) -> CardInstance:
	return CardInstance.new(id, definition, upgraded)


## 手札を hand に、足りない分を斬撃で5枚にそろえる。
static func fill_hand(hand: Array) -> Array[Playable]:
	var cards: Array[Playable] = []
	cards.append_array(hand)
	for i in range(100, 100 + maxi(0, S.HAND_SIZE - hand.size())):
		cards.append(instance(i, CardCatalog.slash))
	return cards


## 英雄の自ターンの途中から始める。手札は hand（足りない分は斬撃で5枚にそろえる）、
## 敵は固有行動 enemy_actions（なければテスト用の手札）。hero_overrides は英雄の陣営の状態の上書き。
static func hero_turn(hand: Array, available: Array, enemy_actions: Array = [], enemy_hp: int = S.HP, random: RandomSource = null, hero_overrides: Dictionary = {}) -> Battle:
	var builder := Builder.new()
	var hero_state := {"hand": fill_hand(hand), "available": available}
	hero_state.merge(hero_overrides, true)
	builder.hero = Builder.CombatantState.new(hero_state)
	if enemy_actions.is_empty():
		builder.enemy = Builder.CombatantState.new({"hp": enemy_hp})
	else:
		builder.enemy = Builder.CombatantState.new({"hp": enemy_hp, "hand": enemy_actions, "draw_count": 1, "max_pool_size": 0})
	builder.random = random if random != null else S.ScriptedRandom.new()
	return builder.build()


## 手番の陣営がこのカードを、指定した色の使えるマナで（印字コストの左から右の順に）使う。
static func play(battle: Battle, card: Playable, colors: Array) -> PlayOutcome:
	return battle.play(PlayRequest.new(card.key, S.ids(battle, colors)))


## 手番の陣営がこのカードを指定した色で使えるか。
static func can_play(battle: Battle, card: Playable, colors: Array) -> bool:
	return battle.can_play(PlayRequest.new(card.key, S.ids(battle, colors)))


## 待機効果のキーの並び。
static func keys_of(effects: Array) -> Array:
	return effects.map(func(e: PendingEffect) -> String: return e.key())
