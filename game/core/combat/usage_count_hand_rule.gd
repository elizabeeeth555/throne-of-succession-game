class_name UsageCountHandRule
extends HeroHandRule
## 使用回数制の手札の規則。手札のカードごとに戦闘中に使える回数があり、使い切ったカードは手札から外れる（捨て札へ移る）。
## 外れたカードの数だけ、次の自ターンの開始時に、控え（サイド）の先頭から順に手札へ補充する。控えが尽きたら手札は減ったままにする。
## 回数は戦闘ごとに作り直すこの規則が持つので、戦闘をまたいで残らない。

## カードの個体の key → 残りの使用回数。手札と控えのすべてを持つ。
var _remaining: Dictionary = {}
## まだ手札へ出ていない控え（補充する順）。
var _side: Array[Playable] = []
## 使い切って外れたが、まだ補充していない数。
var _pending_refills: int = 0


## limits は個体の key → 使用回数（1以上）で、手札と控えのすべての個体を含める。side は補充する順の控え。
## 回数が足りない・1未満・控えのkeyが重複するなど不正なら push_error して null を返す。
static func create(hand: Array[Playable], side: Array[Playable], limits: Dictionary) -> UsageCountHandRule:
	var rule := UsageCountHandRule.new()
	for playable in hand + side:
		if not limits.has(playable.key) or not (limits[playable.key] is int) or limits[playable.key] < 1:
			push_error("使用回数が指定されていないか、1未満です：%s" % str(playable.key))
			return null
		if rule._remaining.has(playable.key):
			push_error("同じキーのカードが重複しています：%s" % str(playable.key))
			return null
		rule._remaining[playable.key] = limits[playable.key]
	rule._side = side.duplicate()
	return rule


## このカードの残りの使用回数。規則が知らないカードは 0。
func remaining_uses(key: Variant) -> int:
	return _remaining.get(key, 0)


## まだ手札へ出ていない控えの枚数。
func side_count() -> int:
	return _side.size()


func on_hero_played(battle: Battle, key: Variant) -> void:
	if not _remaining.has(key):
		return
	_remaining[key] -= 1
	if _remaining[key] > 0:
		return
	if battle.hero.remove_playable(key):
		_pending_refills += 1


func on_hero_turn_started(battle: Battle) -> void:
	while _pending_refills > 0 and not _side.is_empty():
		battle.hero.add_playable(_side.pop_front())
		_pending_refills -= 1
	# 控えが尽きたら、補充できなかった分は諦める（手札は減ったまま）。
	_pending_refills = 0
