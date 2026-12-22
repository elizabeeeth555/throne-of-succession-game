class_name CirculationHandRule
extends HeroHandRule
## 循環制の手札の規則。デッキ全体が1本の列で、手札は列の先頭から手札の枚数ぶん。
## 使ったカードは列の一番後ろへ移り、その場で次のカード（列の先頭から手札の枚数番目）が手札へ入る。使用回数の制限はない。
## 列は戦闘ごとの状態なので、戦闘ごとに作り直す。

## 手札として選べる枚数。
const HAND_SIZES: Array[int] = [3, 5]

## 列（先頭が次に手札へ入る側ではなく、手札の先頭）。手札は先頭から _hand_size 枚。
var _queue: Array[Playable] = []
var _hand_size: int = 0


## deck は列の初期順、hand_size は手札の枚数（HAND_SIZES のどれか）。
## 手札がデッキ以上・hand_size が不正・キーの重複なら push_error して null を返す。
static func create(deck: Array[Playable], hand_size: int) -> CirculationHandRule:
	if not HAND_SIZES.has(hand_size) or hand_size >= deck.size():
		push_error("手札の枚数が不正です：%d（デッキ%d枚）" % [hand_size, deck.size()])
		return null
	var keys: Dictionary = {}
	for playable in deck:
		keys[playable.key] = true
	if keys.size() != deck.size():
		push_error("同じキーのカードが重複しています。")
		return null
	var rule := CirculationHandRule.new()
	rule._queue = deck.duplicate()
	rule._hand_size = hand_size
	return rule


## 戦闘開始時の手札（列の先頭から手札の枚数ぶん）。
func initial_hand() -> Array[Playable]:
	var hand: Array[Playable] = []
	hand.assign(_queue.slice(0, _hand_size))
	return hand


func hand_size() -> int:
	return _hand_size


## 列のうち、まだ手札に入っていない先頭から count 枚（次に手札へ入る順）。
func upcoming(count: int) -> Array[Playable]:
	var result: Array[Playable] = []
	result.assign(_queue.slice(_hand_size, _hand_size + count))
	return result


func on_hero_played(battle: Battle, key: Variant) -> void:
	var index: int = -1
	for i in _hand_size:
		if _queue[i].key == key:
			index = i
			break
	if index < 0:
		return
	var played: Playable = _queue.pop_at(index)
	_queue.append(played)
	if battle.hero.remove_playable(key):
		# 列が詰まり、手札の末尾の位置に次のカードが来る。
		battle.hero.add_playable(_queue[_hand_size - 1])
