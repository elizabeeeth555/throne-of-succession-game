class_name WaitingQueueHandRule
extends HeroHandRule
## 待機キュー付きの循環制の手札の規則（M4-SIM-002）。デッキは先頭が次に手札へ入る1本の列。手札は決まった枚数で、
## 使ったカードは手札から外れて使用済み（待機キュー）に使用順で溜まり、自ターンの終了時にまとめてデッキの後ろへ入る。
## 補充は使った直後で、デッキの先頭のカードが手札の一番右へ入る（使用時の効果の解決が補充より先）。デッキが空なら補充されず、手札は減る。
## 使い切りの効果（CardEffect.exhausts_on_use）のカードは、使用済みにもデッキにも戻らず戦闘から外れる。
## 列は戦闘ごとの状態なので、戦闘ごとに作り直す。

## 手札として選べる枚数。
const HAND_SIZE: int = 3

var _hand_size: int = 0
var _initial_hand: Array[Playable] = []
## デッキ（先頭が次に手札へ入る）。手札と使用済みは含まない。
var _deck: Array[Playable] = []
## 使用済み（使用順）。自ターン終了時にデッキの後ろへ入る。
var _used: Array[Playable] = []
## 使い切りで戦闘から外れたカード（使った順）。
var _exhausted: Array[Playable] = []


## deck は列の初期順（先頭から手札の枚数ぶんが最初の手札）。
## 手札がデッキ以上・キーの重複があれば push_error して null を返す。
static func create(deck: Array[Playable], hand_size: int = HAND_SIZE) -> WaitingQueueHandRule:
	if hand_size < 1 or hand_size >= deck.size():
		push_error("手札の枚数が不正です：%d（デッキ%d枚）" % [hand_size, deck.size()])
		return null
	var keys: Dictionary = {}
	for playable in deck:
		keys[playable.key] = true
	if keys.size() != deck.size():
		push_error("同じキーのカードが重複しています。")
		return null
	var rule := WaitingQueueHandRule.new()
	rule._hand_size = hand_size
	rule._initial_hand.assign(deck.slice(0, hand_size))
	rule._deck.assign(deck.slice(hand_size))
	return rule


## 戦闘開始時の手札（デッキの初期順の先頭から）。
func initial_hand() -> Array[Playable]:
	return _initial_hand.duplicate()


func hand_size() -> int:
	return _hand_size


## デッキの今の並び（先頭が次に手札へ入る）。読み取り用の写し。
func deck_cards() -> Array[Playable]:
	return _deck.duplicate()


## 使用済み（使用順）。読み取り用の写し。
func used_cards() -> Array[Playable]:
	return _used.duplicate()


## 使い切りで戦闘から外れたカード（使った順）。読み取り用の写し。
func exhausted_cards() -> Array[Playable]:
	return _exhausted.duplicate()


## デッキの先頭から count 枚（次に手札へ入る順）。
func upcoming(count: int) -> Array[Playable]:
	var result: Array[Playable] = []
	result.assign(_deck.slice(0, count))
	return result


func on_hero_played(battle: Battle, key: Variant) -> void:
	var played: Playable = battle.hero.find_playable(key)
	if played == null or not battle.hero.remove_playable(key):
		return
	if played.effect.exhausts_on_use():
		_exhausted.append(played)
	else:
		_used.append(played)
	if not _deck.is_empty():
		battle.hero.add_playable(_deck.pop_front())


func on_hero_turn_ended(_battle: Battle) -> void:
	_deck.append_array(_used)
	_used.clear()
