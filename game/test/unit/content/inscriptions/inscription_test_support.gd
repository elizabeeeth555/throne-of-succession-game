extends RefCounted
## 刻印のテストの補助：刻印（条件×効果）を持つ英雄の自ターンの途中の戦闘。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")


## 刻印を持つ英雄の自ターンの途中。hero_overrides・enemy_overrides は C.versus と同じ（"carried" で持ち越しのマナ）。
static func versus(condition: String, effect: String, hand: Array, available: Array, hero_overrides: Dictionary = {}, enemy_overrides: Dictionary = {}, color: Variant = null) -> Battle:
	var overrides: Dictionary = hero_overrides.duplicate()
	overrides["inscription"] = InscriptionCatalog.build(Inscription.new(condition, color, effect))
	return C.versus(hand, available, overrides, enemy_overrides)


## 今の自ターンに、刻印が発動したか。
static func fired(battle: Battle) -> bool:
	return battle.hero.turn_record.inscription_fired


## 使えるマナのうち、この色の個体のID（前から n 番目）。
static func nth(battle: Battle, color: int, n: int = 0) -> int:
	var seen: int = 0
	for mana in battle.hero.available_mana:
		if mana.color == color:
			if seen == n:
				return mana.id
			seen += 1
	return -1


## 手番の陣営がこのカードを、指定のID（印字コストの左から右）で使う。
static func play_ids(battle: Battle, card: Playable, ids: Array[int], colors: Array[int] = [], pending_choices: Dictionary = {}) -> PlayOutcome:
	return battle.play(PlayRequest.new(card.key, ids, null, [] as Array[int], pending_choices, colors))
