class_name WaitingQueueHandRule
extends HeroHandRule
## 待機キュー付きの循環制の手札の規則（M4-SIM-002）。デッキは先頭が次に手札へ入る1本の列。手札は決まった枚数で、
## 使ったカードは手札から外れて使用済み（待機キュー）に使用順で溜まり、自ターンの終了時にまとめてデッキの後ろへ入る。
## 補充は使った直後で、デッキの先頭のカードが手札の一番右へ入る（使用時の効果の解決が補充より先）。手札が決まった枚数に満ちるまで入れ、デッキが空なら補充されず手札は減る。
## 使い切りの効果（CardEffect.exhausts_on_use）のカードは、使用済みにもデッキにも戻らず戦闘から外れる。
## デッキ・使用済み・使い切りは CardColumn が持ち、戦闘が始まると英雄に付けて、列の操作（入替・整列・底送り・再演・サーチ）の効果が使えるようにする。
## ターン開始時にデッキトップなら、そのターンコスト0のカード（予約砲）もここで決める。
## 列は戦闘ごとの状態なので、戦闘ごとに作り直す。

## 手札として選べる枚数。
const HAND_SIZE: int = 3

var _hand_size: int = 0
var _initial_hand: Array[Playable] = []
var _column: CardColumn = null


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
	var rest: Array[Playable] = []
	rest.assign(deck.slice(hand_size))
	rule._column = CardColumn.create(rest)
	return rule


## 戦闘開始時の手札（デッキの初期順の先頭から）。
func initial_hand() -> Array[Playable]:
	return _initial_hand.duplicate()


func hand_size() -> int:
	return _hand_size


## デッキ・使用済み・使い切りを持つ列。
func column() -> CardColumn:
	return _column


## デッキの今の並び（先頭が次に手札へ入る）。読み取り用の写し。
func deck_cards() -> Array[Playable]:
	return _column.deck_cards()


## 使用済み（使用順）。読み取り用の写し。
func used_cards() -> Array[Playable]:
	return _column.used_cards()


## 使い切りで戦闘から外れたカード（使った順）。読み取り用の写し。
func exhausted_cards() -> Array[Playable]:
	return _column.exhausted_cards()


## デッキの先頭から count 枚（次に手札へ入る順）。
func upcoming(count: int) -> Array[Playable]:
	return _column.upcoming(count)


func on_battle_started(battle: Battle) -> void:
	battle.hero.column = _column
	_mark_top_free()


func on_hero_played(battle: Battle, key: Variant) -> void:
	var played: Playable = battle.hero.find_playable(key)
	if played == null or not battle.hero.remove_playable(key):
		return
	_column.note_used(played, played.effect.exhausts_on_use())
	while battle.hero.playables.size() < _hand_size and _column.deck_size() > 0:
		battle.hero.add_playable(_column.take_top())


func on_hero_turn_started(_battle: Battle) -> void:
	_mark_top_free()


func on_hero_turn_ended(_battle: Battle) -> void:
	_column.end_turn()


# ターン開始時にデッキトップのカードが、トップならコスト0の効果（予約砲）なら、そのターンコスト0にする。
func _mark_top_free() -> void:
	var top: Playable = _column.top()
	if top != null and top.effect.frees_when_top_at_turn_start():
		_column.mark_free(top.key)
