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


## 英雄の自ターンの途中。英雄・敵の状態を {項目名: 値} で上書きする（敵の手札は既定のテスト用。HPは40）。
## マナIDは、英雄の使えるマナ→英雄のプール→敵の使えるマナ→敵のプールの順に1から振る。
static func versus(hand: Array, available: Array, hero_overrides: Dictionary = {}, enemy_overrides: Dictionary = {}) -> Battle:
	var builder := Builder.new()
	var hero_state := {"hand": fill_hand(hand), "available": available, "draw_count": maxi(S.DRAW_COUNT, available.size())}
	hero_state.merge(hero_overrides, true)
	builder.hero = Builder.CombatantState.new(hero_state)
	builder.enemy = Builder.CombatantState.new(enemy_overrides)
	builder.random = S.ScriptedRandom.new()
	return builder.build()


## 手番の陣営がこのカードを、選択つきで使う。pending_choices は待機効果のキー→選んだ実マナのID。
static func play_with(battle: Battle, card: Playable, colors: Array, choice: Variant = null, extra_colors: Array = [], pending_choices: Dictionary = {}) -> PlayOutcome:
	var all_colors: Array = colors + extra_colors
	var all_ids: Array[int] = S.ids(battle, all_colors)
	var extra: Array[int] = all_ids.slice(colors.size())
	return battle.play(PlayRequest.new(card.key, all_ids.slice(0, colors.size()), choice, extra, pending_choices))


## 手番の陣営がこのカードを、指定した色の使えるマナで（印字コストの左から右の順に）使う。
static func play(battle: Battle, card: Playable, colors: Array) -> PlayOutcome:
	return battle.play(PlayRequest.new(card.key, S.ids(battle, colors)))


## 手番の陣営がこのカードを指定した色で使えるか。
static func can_play(battle: Battle, card: Playable, colors: Array) -> bool:
	return battle.can_play(PlayRequest.new(card.key, S.ids(battle, colors)))


## 待機効果のキーの並び。
static func keys_of(effects: Array) -> Array:
	return effects.map(func(e: PendingEffect) -> String: return e.key())
