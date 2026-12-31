class_name CardColumn
extends RefCounted
## 循環制（M4-SIM-002）の、手札以外のカードの置き場：デッキ（先頭が次に手札へ入る）・使用済み（使用順）・使い切り。
## 手札は陣営（Combatant.playables）が持つ。列の操作（入替・整列・底送り・再演・サーチ）と、そのターンの記録
## （転位したカード・コスト0になったカード・使用済みの支払い結果）もここが持つ。
## 操作は状態を変えて、起きたこと（転位したカード・使用済みから戻ったカード・トップから外れたカード）を返すだけで、
## 受け手の反応（バリア・追加抽選・手札へ戻る）は Battle が解決する。列は戦闘ごとの状態なので、戦闘ごとに作り直す。
## 転位＝効果によってデッキ内の位置が変わること、またはデッキに入ること（手札への移動・ターン終了時の使用済みの戻りは含めない）。

var _deck: Array[Playable] = []
var _used: Array[Playable] = []
var _exhausted: Array[Playable] = []
## このターンに転位したカードの個体ID（重複なし）。
var _shifted_keys: Dictionary = {}
## このターンにコスト0で使えるカードの個体ID（響き札・予約砲）。
var _free_keys: Dictionary = {}
## 個体ID → {colors: 数える色（Array[int]）, free: コスト0で使ったか}。使用済みの色数条件と表示に使う。
var _payments: Dictionary = {}


static func create(deck: Array[Playable]) -> CardColumn:
	var column := CardColumn.new()
	column._deck.assign(deck)
	return column


func copy() -> CardColumn:
	var result := CardColumn.new()
	result._deck = _deck.duplicate()
	result._used = _used.duplicate()
	result._exhausted = _exhausted.duplicate()
	result._shifted_keys = _shifted_keys.duplicate()
	result._free_keys = _free_keys.duplicate()
	result._payments = _payments.duplicate(true)
	return result


## デッキの今の並び（先頭が次に手札へ入る）。読み取り用の写し。
func deck_cards() -> Array[Playable]:
	return _deck.duplicate()


## 使用済み（使用順）。読み取り用の写し。
func used_cards() -> Array[Playable]:
	return _used.duplicate()


## 使い切りで戦闘から外れたカード（使った順）。読み取り用の写し。
func exhausted_cards() -> Array[Playable]:
	return _exhausted.duplicate()


func upcoming(count: int) -> Array[Playable]:
	var result: Array[Playable] = []
	result.assign(_deck.slice(0, count))
	return result


func deck_size() -> int:
	return _deck.size()


## デッキの先頭。空なら null。
func top() -> Playable:
	return _deck[0] if not _deck.is_empty() else null


func has_in_deck(key: Variant) -> bool:
	return _find(_deck, key) >= 0


func has_in_used(key: Variant) -> bool:
	return _find(_used, key) >= 0


## デッキの先頭を取り出す（補充）。空なら null。転位ではない。
func take_top() -> Playable:
	return _deck.pop_front() if not _deck.is_empty() else null


## 使ったカードを使用済み（使い切りなら戦闘から外れた置き場）へ入れる。
func note_used(card: Playable, exhausts: bool) -> void:
	_free_keys.erase(card.key)
	if exhausts:
		_exhausted.append(card)
	else:
		_used.append(card)


## 自ターンの終了：使用済みをまとめてデッキの後ろへ入れる（効果による移動ではないので転位ではない）。そのターンの記録を消す。
func end_turn() -> void:
	for card in _used:
		_payments.erase(card.key)
	_deck.append_array(_used)
	_used.clear()
	_shifted_keys.clear()
	_free_keys.clear()


# --- 支払い結果（使用済みの色数条件・表示） ---

## 使ったカードの支払い結果を残す。colors は数える色（赤・青・黄。重複可）、free はコスト0（踏み倒し）で使ったか。
func set_payment(key: Variant, colors: Array[int], free: bool) -> void:
	_payments[key] = {"colors": colors.duplicate(), "free": free}


## 使ったカードの数える色。残っていなければ空。
func counted_colors_of(key: Variant) -> Array[int]:
	var result: Array[int] = []
	if _payments.has(key):
		result.assign(_payments[key]["colors"])
	return result


## 使ったカードをコスト0で使ったか。
func was_free(key: Variant) -> bool:
	return _payments.has(key) and _payments[key]["free"]


## 使用済み全体で数える色（重複なし。赤・青・黄の順）。
func used_colors() -> Array[int]:
	var result: Array[int] = []
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		for card in _used:
			if counted_colors_of(card.key).has(color):
				result.append(color)
				break
	return result


# --- このターンの記録 ---

func is_free(key: Variant) -> bool:
	return _free_keys.has(key)


func mark_free(key: Variant) -> void:
	_free_keys[key] = true


## このターンに転位したカードの枚数（同じカードは1枚と数える）。
func shifted_count() -> int:
	return _shifted_keys.size()


# --- 列の操作（効果による移動）。返すのは {moved, returned, left_top} ---
# moved：転位したカード（起きた順）、returned：そのうち使用済みからデッキへ戻ったカード、left_top：操作でデッキトップから外れてデッキに残るカード（なければ null）。

## 入替：デッキ最上と最下を入れ替える。デッキが2枚未満なら何も起きない。
func swap_ends() -> Dictionary:
	if _deck.size() < 2:
		return _result([], [], null)
	var old_top: Playable = _deck[0]
	var old_bottom: Playable = _deck[_deck.size() - 1]
	_deck[0] = old_bottom
	_deck[_deck.size() - 1] = old_top
	return _result([old_top, old_bottom], [], old_top)


## 整列：デッキの上 count 枚を、keys（上から）の順に並べ替える。keys が上 count 枚と同じ集合でなければ push_error して何もしない。
## 位置が変わったカードが転位したカード。
func reorder_top(count: int, keys: Array) -> Dictionary:
	var size: int = mini(count, _deck.size())
	var current: Array[Playable] = []
	current.assign(_deck.slice(0, size))
	if keys.size() != size:
		push_error("整列の指定が上%d枚と合いません。" % size)
		return _result([], [], null)
	var ordered: Array[Playable] = []
	for key in keys:
		var index: int = _find(current, key)
		if index < 0 or ordered.has(current[index]):
			push_error("整列の指定が上%d枚と合いません。" % size)
			return _result([], [], null)
		ordered.append(current[index])
	var old_top: Playable = top()
	var moved: Array[Playable] = []
	for i in size:
		if ordered[i] != current[i]:
			moved.append(ordered[i])
		_deck[i] = ordered[i]
	return _result(moved, [], old_top)


## 底送り：使用済みの1枚をデッキの一番下へ送る。使用済みになければ push_error して何もしない。
func send_to_bottom(key: Variant) -> Dictionary:
	var index: int = _find(_used, key)
	if index < 0:
		push_error("底送りのカードが使用済みにありません：%s" % str(key))
		return _result([], [], null)
	var card: Playable = _used.pop_at(index)
	_payments.erase(card.key)
	var old_top: Playable = top()
	_deck.append(card)
	return _result([card], [card], old_top)


## 再演：使用済みを全て、使用した順の逆順でデッキの先頭へ（最後に使ったカードが先頭）。
func replay() -> Dictionary:
	if _used.is_empty():
		return _result([], [], null)
	var old_top: Playable = top()
	var cards: Array[Playable] = _used.duplicate()
	cards.reverse()
	for card in cards:
		_payments.erase(card.key)
	_used.clear()
	var rebuilt: Array[Playable] = []
	rebuilt.append_array(cards)
	rebuilt.append_array(_deck)
	_deck = rebuilt
	return _result(cards, cards, old_top)


## サーチ：デッキからこのカードを取り出して返す（手札へ入れるのは呼び出し側）。転位ではない。デッキにないキーは push_error して無視する。
func take_from_deck(keys: Array) -> Array[Playable]:
	var taken: Array[Playable] = []
	for key in keys:
		var index: int = _find(_deck, key)
		if index < 0:
			push_error("デッキにないカードです：%s" % str(key))
			continue
		taken.append(_deck.pop_at(index))
	return taken


# 操作の結果。left_top は、操作の前のトップのカードが、今もデッキにあってトップではなくなっているときだけ。
func _result(moved: Array[Playable], returned: Array[Playable], old_top: Playable) -> Dictionary:
	for card in moved:
		_shifted_keys[card.key] = true
	var left_top: Playable = null
	if old_top != null and top() != old_top and _deck.has(old_top):
		left_top = old_top
	return {"moved": moved, "returned": returned, "left_top": left_top}


static func _find(cards: Array[Playable], key: Variant) -> int:
	for i in cards.size():
		if cards[i].key == key:
			return i
	return -1
