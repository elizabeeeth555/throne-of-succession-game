class_name ManaOrb
extends Control
## マナ1個・コストの枠1つの玉（M4-UI-001：円形・属性色、持越は角型枠、選択は金枠＋識別を隠さないチェック、袋の引き済み・敵の使用済みは中抜き）。
## 表示だけで入力は受けない（押せる玉はボタンの子にする。使用済みの玉は表示名を出すため指したときだけ反応する）。

const _FRAME_PADDING: float = 3.0

const SCENE_PATH: String = "res://Parts/ManaOrb.tscn"

var _fill: Color = Color.GRAY
var _diameter: float = 28.0
var _is_carried: bool = false
var _is_selected: bool = false
var _is_ghost: bool = false
var _is_empty: bool = false
var _is_any_slot: bool = false
var _is_next: bool = false
var _is_undetermined: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 玉の部品を1つ作る（表示は show_〜 で決める）。
static func create() -> ManaOrb:
	return (load(SCENE_PATH) as PackedScene).instantiate() as ManaOrb


## container の中の玉（ManaOrb）をちょうど count 個にし、i 番目の玉を configure(orb, i) で表示する。
## 既にある玉は作り直さずに使い回し、足りない分だけ増やし、余った分だけ取り除く。玉でない子（「—」のラベルなど）には触らない。
static func sync(container: Node, count: int, configure: Callable) -> void:
	var orbs: Array[ManaOrb] = []
	for child in container.get_children():
		if child is ManaOrb:
			orbs.append(child)

	while orbs.size() > count:
		var surplus: ManaOrb = orbs.pop_back()
		container.remove_child(surplus)
		surplus.queue_free()

	while orbs.size() < count:
		var added := ManaOrb.create()
		container.add_child(added)
		orbs.append(added)

	for i in count:
		configure.call(orbs[i], i)


## 実マナの玉。持ち越し分は角型枠を付ける。
static func for_mana(mana: Mana, diameter: float, selected: bool = false) -> ManaOrb:
	var orb := ManaOrb.create()
	orb.show_mana(mana, diameter, selected)
	return orb


## 実マナの種類の玉（支払いの選択肢）。
static func for_kind(kind: ManaKind, diameter: float, selected: bool) -> ManaOrb:
	var orb := ManaOrb.create()
	orb.show_kind(kind, diameter, selected)
	return orb


## 印字コストの枠の玉。任意枠は灰色に星。
static func for_slot(slot: int, diameter: float) -> ManaOrb:
	var orb := ManaOrb.create()
	orb.show_slot(slot, diameter)
	return orb


## 袋の色ごとの行の玉。引き済みは中抜き。
static func for_bag(color: int, diameter: float, drawn: bool) -> ManaOrb:
	var orb := ManaOrb.create()
	orb.show_bag(color, diameter, drawn)
	return orb


## 使用済みの実マナの玉（支払いに使ったもの）。
static func for_used(mana: Mana, diameter: float) -> ManaOrb:
	var orb := ManaOrb.create()
	orb.show_used(mana, diameter)
	return orb


## 敵の公開順列の玉。
static func for_upcoming(color: int, diameter: float, is_next: bool) -> ManaOrb:
	var orb := ManaOrb.create()
	orb.show_upcoming(color, diameter, is_next)
	return orb


## 敵の公開順列の未生成の末尾。
static func undetermined(diameter: float, is_next: bool = false) -> ManaOrb:
	var orb := ManaOrb.create()
	orb.show_undetermined(diameter, is_next)
	return orb


## 空いている枠（プールの空き）。
static func empty_slot(diameter: float, carried_frame: bool) -> ManaOrb:
	var orb := ManaOrb.create()
	orb.show_empty_slot(diameter, carried_frame)
	return orb


## 実マナの玉にする。持ち越し分は角型枠を付ける。
func show_mana(mana: Mana, diameter: float, selected: bool = false) -> void:
	_set_look(Palette.of_color(mana.color), diameter, mana.is_carried, selected)


## 実マナの種類の玉にする（支払いの選択肢）。
func show_kind(kind: ManaKind, diameter: float, selected: bool) -> void:
	_set_look(Palette.of_color(kind.color), diameter, kind.is_carried, selected)


## 印字コストの枠の玉にする。任意枠は灰色に星。
func show_slot(slot: int, diameter: float) -> void:
	_set_look(Palette.of_slot(slot), diameter)
	_is_any_slot = slot == CostSlot.ANY


## 袋の色ごとの行の玉にする。引き済みは中抜き。
func show_bag(color: int, diameter: float, drawn: bool) -> void:
	_set_look(Palette.of_color(color), diameter)
	_is_ghost = drawn


## 使用済みの実マナの玉にする。中抜きで、持ち越し分なら角型枠を残す。
## 見た目は袋の引き済みと同じ中抜きだが意味が違うので、指したときの表示名は「使用済み」にする。
func show_used(mana: Mana, diameter: float) -> void:
	_set_look(Palette.of_color(mana.color), diameter, mana.is_carried)
	_is_ghost = true
	tooltip_text = "使用済み"
	mouse_filter = Control.MOUSE_FILTER_PASS


## 敵の公開順列の玉にする。生成済みなので減光せず、次回の抽選で引く個体（is_next）だけ金枠で強調する。
func show_upcoming(color: int, diameter: float, is_next: bool) -> void:
	_set_look(Palette.of_color(color), diameter, false, is_next)
	_is_next = is_next
	tooltip_text = "次回の抽選で引く" if is_next else "抽選順"
	mouse_filter = Control.MOUSE_FILTER_PASS


## 敵の公開順列の未生成の末尾（予約袋がまだ生成されていない部分）にする。
## 次回の抽選で引く枠に入る分（is_next）は、既知の個体と同じ金枠で強調する（「？」は維持）。
func show_undetermined(diameter: float, is_next: bool = false) -> void:
	_set_look(Palette.MUTED, diameter, false, is_next)
	_is_undetermined = true
	_is_next = is_next
	tooltip_text = "未定（次回の抽選で引く。予約袋はまだ生成されていない）" if is_next else "未定（予約袋はまだ生成されていない）"
	mouse_filter = Control.MOUSE_FILTER_PASS


## 空いている枠（プールの空き）にする。
func show_empty_slot(diameter: float, carried_frame: bool) -> void:
	_set_look(Palette.MUTED, diameter, carried_frame)
	_is_empty = true


## 表示の種類を全部まっさらにしてから、色・大きさ・枠を決める（使い回した玉に前の表示を残さない）。
func _set_look(fill: Color, diameter: float, carried: bool = false, selected: bool = false) -> void:
	_fill = fill
	_diameter = diameter
	_is_carried = carried
	_is_selected = selected
	_is_ghost = false
	_is_empty = false
	_is_any_slot = false
	_is_next = false
	_is_undetermined = false
	tooltip_text = ""
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var size_value: float = diameter + (_FRAME_PADDING * 2 if carried else 0.0) + (4.0 if selected else 0.0)
	custom_minimum_size = Vector2(size_value, size_value)
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size / 2
	var radius: float = _diameter / 2
	if _is_carried:
		var half: float = radius + _FRAME_PADDING
		var frame := Rect2(center - Vector2(half, half), Vector2(half * 2, half * 2))
		draw_rect(frame, Color("#27323f"))
		draw_rect(frame, Color("#8194a8"), false, 1.0)

	if _is_undetermined:
		draw_arc(center, radius - 1, 0, TAU, 32, Color(_fill, 0.45), 1.0, true)
		var font := ThemeDB.fallback_font
		var font_size: int = roundi(_diameter * 0.8)
		draw_string(font, center + Vector2(-_diameter * 0.2, font_size * 0.33), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(_fill, 0.8))
	elif _is_empty:
		draw_arc(center, radius - 1, 0, TAU, 32, Color(_fill, 0.7), 1.0, true)
	elif _is_ghost:
		draw_arc(center, radius - 1, 0, TAU, 32, Color(_fill, 0.55), 2.0, true)
	else:
		draw_circle(center, radius, _fill)
		draw_arc(center, radius, 0, TAU, 32, Color(1, 1, 1, 0.22), 1.0, true)

	if _is_any_slot:
		_draw_star(center, radius * 0.6, Color("#e5e5e5"))

	if _is_selected:
		draw_arc(center, radius + 2.5, 0, TAU, 40, Palette.GOLD_LIGHT, 2.0, true)
		# チェックは右下の外側に置き、色・持越の識別を隠さない。
		if _is_next:
			return
		var check: Vector2 = center + Vector2(radius * 0.75, radius * 0.75)
		draw_circle(check, 6.0, Color("#e6ce91"))
		draw_polyline(PackedVector2Array([check + Vector2(-3, 0), check + Vector2(-1, 2.5), check + Vector2(3, -2.5)]), Color("#1b2430"), 1.6, true)


func _draw_star(center: Vector2, star_size: float, color: Color) -> void:
	var inner: float = star_size * 0.35
	var points := PackedVector2Array()
	for i in 8:
		var angle: float = PI / 4 * i - PI / 2
		var length: float = star_size if i % 2 == 0 else inner
		points.append(center + Vector2(cos(angle), sin(angle)) * length)
	draw_colored_polygon(points, color)
