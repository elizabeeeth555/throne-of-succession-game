class_name PaymentSelection
extends RefCounted
## 支払いの選択の状態。枠ごとに払うマナの種類（色・持ち越し）を選び、全部の枠がそろったら Battle.play に渡す要求にする。
## 合法な支払い（PaymentOptions）から作り、選べる種類・自動選択・選び直しのときの整合を持つ。

## 使うもの。
var playable: Variant

var _options: Array[PaymentOption]
var _selected: Array = []
var _choices: Array = []


## 支払いが1つもない（使えない）か、支払いごとに枠の数が違う場合は、push_error して null を返す。
static func create(p_playable: Variant, p_options: Array[PaymentOption]) -> PaymentSelection:
	if p_options.is_empty():
		push_error("支払いがありません（使えないカード・固有行動です）。")
		return null
	var slot_count: int = p_options[0].kinds.size()
	for option in p_options:
		if option.kinds.size() != slot_count or option.payment.size() != slot_count:
			push_error("支払いごとに枠の数が違います。")
			return null
	var selection := PaymentSelection.new()
	selection.playable = p_playable
	selection._options = p_options
	for slot in slot_count:
		var distinct: Array[ManaKind] = []
		for option in p_options:
			var kind: ManaKind = option.kinds[slot]
			if not distinct.any(func(k: ManaKind) -> bool: return k.equals(kind)):
				distinct.append(kind)
		distinct.sort_custom(func(a: ManaKind, b: ManaKind) -> bool: return a.compare_to(b) < 0)
		selection._choices.append(distinct)
		selection._selected.append(null)

	# 支払いが1通りなら全部の枠、複数でも種類が1つしかない枠は、選ぶ余地がないので選んでおく（実質1通りなら自動選択）。
	for slot in slot_count:
		if selection._choices[slot].size() == 1:
			selection._selected[slot] = selection._choices[slot][0]
	return selection


## 枠の数（印字コストの枠の数）。
func slot_count() -> int:
	return _selected.size()


## 全部の枠で払うマナの種類が選ばれているか。
func is_complete() -> bool:
	return not _selected.has(null)


## この枠に選べる種類（色→持ち越しの順）。枠が範囲外ならエラーにして空。
func choices_for(slot: int) -> Array[ManaKind]:
	var result: Array[ManaKind] = []
	if not _check_slot(slot):
		return result
	result.assign(_choices[slot])
	return result


## この枠で選ばれている種類。未選択なら null。枠が範囲外ならエラーにして null。
func selected_kind(slot: int) -> ManaKind:
	if not _check_slot(slot):
		return null
	return _selected[slot]


## この枠で払う種類を選ぶ。ほかの枠の選択は、組み合わせとして成り立つものだけ残す（成り立たなくなった枠は未選択に戻す）。
## 枠が範囲外、またはその枠に選べない種類なら、エラーにして何も変えずに false。
func select(slot: int, kind: ManaKind) -> bool:
	if not _check_slot(slot):
		return false
	if not _choices[slot].any(func(k: ManaKind) -> bool: return k.equals(kind)):
		push_error("%d枠目には %s を払えません。" % [slot + 1, str(kind)])
		return false

	_selected[slot] = kind
	var kept: Array = []
	kept.resize(_selected.size())
	kept[slot] = kind
	for other in _selected.size():
		if other == slot or _selected[other] == null:
			continue
		kept[other] = _selected[other]
		if not _options.any(func(o: PaymentOption) -> bool: return _matches(o, kept)):
			kept[other] = null
	_selected = kept
	return true


## 選んだ種類の並びを、Battle.play に渡す要求にする。選んでいない枠があれば、エラーにして null。
func to_request() -> PlayRequest:
	if not is_complete():
		push_error("選んでいない枠があります。")
		return null
	# 支払いは種類の並びで1つにまとめてあるので、全部の枠がそろう支払いは1つだけ。
	for option in _options:
		if _matches(option, _selected):
			return PlayRequest.new(playable, option.payment, null, [] as Array[int], {}, option.paid_colors)
	push_error("選んだ種類に合う支払いがありません。")
	return null


static func _matches(option: PaymentOption, selected: Array) -> bool:
	for slot in selected.size():
		if selected[slot] != null and not selected[slot].equals(option.kinds[slot]):
			return false
	return true


func _check_slot(slot: int) -> bool:
	if slot < 0 or slot >= _selected.size():
		push_error("枠は0〜%dです：%d" % [_selected.size() - 1, slot])
		return false
	return true
