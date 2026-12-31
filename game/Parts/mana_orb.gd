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
## 特殊マナの見た目：白（輝き）・爆弾（暗色＋導火線。強い爆弾は赤い輪）・強化（ManaEnhancement。攻撃は剣、防御は盾の印）。
var _is_white: bool = false
var _is_bomb: bool = false
var _is_strong_bomb: bool = false
var _enhancement: int = ManaEnhancement.NONE
## 代償（バリア・ライフ）で払う枠の玉に出す文字（実マナなら空）。
var _substitute_text: String = ""
## 白マナを払う色として示すときの色（ManaColor。-1なら示さない）。
var _paid_as: int = -1
## 新しく入った玉の短い移動演出（M4-UI-001「短い移動演出」）の長さ（秒）と、上からずれて入る距離（px）。0なら演出しない。
@export var arrival_seconds: float = 0.18
@export var arrival_distance: float = 10.0
## 移動演出の残り（1＝入り始め、0＝定位置）。描画だけをずらし、配置（コンテナが決める位置）は変えない。
var _arrival: float = 0.0:
	set(value):
		_arrival = value
		queue_redraw()
var _arrival_tween: Tween = null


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
static func for_upcoming(token: int, diameter: float, is_next: bool) -> ManaOrb:
	var orb := ManaOrb.create()
	orb.show_upcoming(token, diameter, is_next)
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
	_set_special(mana.color, mana.enhancement)


## 実マナの種類の玉にする（支払いの選択肢）。
## 白、または彩換で別の色として払う実マナは、払う色を小さな丸で添える。
func show_kind(kind: ManaKind, diameter: float, selected: bool) -> void:
	if kind.substitute != SubstitutePayment.NONE:
		# 代償（バリア・ライフ）で払う枠は、実マナではないので灰色の玉に方式の文字を出す。
		_set_look(Palette.MUTED, diameter, false, selected)
		_substitute_text = "盾" if kind.substitute == SubstitutePayment.BARRIER else "命"
		return
	_set_look(Palette.of_color(kind.color), diameter, kind.is_carried, selected)
	_set_special(kind.color, kind.enhancement)
	if kind.paid_as != kind.color:
		_paid_as = kind.paid_as


## 印字コストの枠の玉にする。任意枠は灰色に星。
func show_slot(slot: int, diameter: float) -> void:
	_set_look(Palette.of_slot(slot), diameter)
	_is_any_slot = slot == CostSlot.ANY


## 袋の色ごとの行の玉にする。引き済みは中抜き。
func show_bag(color: int, diameter: float, drawn: bool) -> void:
	_set_look(Palette.of_color(color), diameter)
	_is_ghost = drawn


## 袋の個体1個（トークン）の玉にする（白・爆弾・強化つきも見分けられる）。
func show_token(token: int, diameter: float, selected: bool = false) -> void:
	_set_look(Palette.of_color(BagToken.face(token)), diameter, false, selected)
	_set_special(BagToken.face(token), BagToken.enhancement(token), BagToken.is_strong_bomb(token))
	tooltip_text = GameText.token(token)
	mouse_filter = Control.MOUSE_FILTER_PASS


## 使用済みの実マナの玉にする。中抜きで、持ち越し分なら角型枠を残す。
## 見た目は袋の引き済みと同じ中抜きだが意味が違うので、指したときの表示名は「使用済み」にする。
func show_used(mana: Mana, diameter: float) -> void:
	_set_look(Palette.of_color(mana.color), diameter, mana.is_carried)
	_set_special(mana.color, mana.enhancement)
	_is_ghost = true
	tooltip_text = "使用済み"
	mouse_filter = Control.MOUSE_FILTER_PASS


## 敵の公開順列の玉にする。生成済みなので減光せず、次回の抽選で引く個体（is_next）だけ金枠で強調する。
## token は袋の個体（白・爆弾・強化つきも見分けられる）。
func show_upcoming(token: int, diameter: float, is_next: bool) -> void:
	_set_look(Palette.of_color(BagToken.face(token)), diameter, false, is_next)
	_set_special(BagToken.face(token), BagToken.enhancement(token), BagToken.is_strong_bomb(token))
	_is_next = is_next
	tooltip_text = "%s（%s）" % [GameText.token(token), "次回の抽選で引く" if is_next else "抽選順"]
	mouse_filter = Control.MOUSE_FILTER_PASS


## 敵の公開順列の未生成の末尾（予約袋がまだ生成されていない部分）にする。
## 次回の抽選で引く枠に入る分（is_next）は、既知の個体と同じ金枠で強調する（「？」は維持）。
func show_undetermined(diameter: float, is_next: bool = false) -> void:
	_set_look(Palette.MUTED, diameter, false, is_next)
	_is_undetermined = true
	_is_next = is_next
	tooltip_text = "未定（次回の抽選で引く。予約袋はまだ生成されていない）" if is_next else "未定（予約袋はまだ生成されていない）"
	mouse_filter = Control.MOUSE_FILTER_PASS


## 指したときに出す詳細（ホバー詳細）。show_〜 の後に呼ぶ（show_〜 は詳細を消す）。
func show_detail(text: String) -> void:
	tooltip_text = text
	mouse_filter = Control.MOUSE_FILTER_PASS if text != "" else Control.MOUSE_FILTER_IGNORE


## 新しく入った玉の短い移動演出（少し上から定位置へ下りながら現れる）。常時の発光などはしない。
func play_arrival() -> void:
	if arrival_seconds <= 0.0 or not is_inside_tree():
		return
	if _arrival_tween != null:
		_arrival_tween.kill()
	_arrival = 1.0
	_arrival_tween = create_tween()
	_arrival_tween.tween_property(self, "_arrival", 0.0, arrival_seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## 移動演出の途中か（テストと表示の確認に使う）。
func is_arriving() -> bool:
	return _arrival > 0.0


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
	_is_white = false
	_is_bomb = false
	_is_strong_bomb = false
	_enhancement = ManaEnhancement.NONE
	_substitute_text = ""
	_paid_as = -1
	tooltip_text = ""
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var size_value: float = diameter + (_FRAME_PADDING * 2 if carried else 0.0) + (4.0 if selected else 0.0)
	custom_minimum_size = Vector2(size_value, size_value)
	queue_redraw()


## 面（白・爆弾）と強化の見た目を決める。_set_look の後に呼ぶ。
func _set_special(face: int, enhancement: int, strong: bool = false) -> void:
	_is_white = face == ManaColor.WHITE
	_is_bomb = face == ManaColor.BOMB
	_is_strong_bomb = strong
	_enhancement = enhancement


func _draw() -> void:
	if _arrival > 0.0:
		draw_set_transform(Vector2(0, -arrival_distance * _arrival))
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
	if _substitute_text != "":
		var font := ThemeDB.fallback_font
		var font_size: int = roundi(_diameter * 0.55)
		draw_string(font, center + Vector2(-_diameter * 0.28, font_size * 0.35), _substitute_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#1b2430"))

	if _is_white and not _is_ghost and not _is_empty and not _is_undetermined:
		# 白は輝き（外側の淡い金の輪と、中心の十字の光）で見分ける。
		draw_arc(center, radius + 1.0, 0, TAU, 40, Color("#f2dc9a"), 2.0, true)
		var shine: float = radius * 0.55
		draw_line(center - Vector2(shine, 0), center + Vector2(shine, 0), Color(1, 1, 1, 0.9), 1.5, true)
		draw_line(center - Vector2(0, shine), center + Vector2(0, shine), Color(1, 1, 1, 0.9), 1.5, true)
	elif _is_bomb and not _is_ghost:
		# 爆弾は暗色の玉に導火線と火花。強い爆弾（爆撃＋）は赤い輪を足す。
		var top: Vector2 = center + Vector2(radius * 0.35, -radius * 0.85)
		draw_line(center + Vector2(radius * 0.2, -radius * 0.6), top, Color("#c9b88a"), 1.5, true)
		draw_circle(top, maxf(radius * 0.22, 2.0), Color("#f0883e"))
		if _is_strong_bomb:
			draw_arc(center, radius - 1.0, 0, TAU, 32, Color("#e05a4c"), 2.0, true)

	if _paid_as >= 0 and not _is_ghost and not _is_empty and not _is_undetermined:
		draw_circle(center + Vector2(radius * 0.7, -radius * 0.7), maxf(radius * 0.38, 4.0), Palette.of_color(_paid_as))
		draw_arc(center + Vector2(radius * 0.7, -radius * 0.7), maxf(radius * 0.38, 4.0), 0, TAU, 16, Color("#1b2430"), 1.0, true)

	if _enhancement != ManaEnhancement.NONE and not _is_ghost and not _is_empty:
		_draw_enhancement_badge(center, radius)

	if _is_selected:
		draw_arc(center, radius + 2.5, 0, TAU, 40, Palette.GOLD_LIGHT, 2.0, true)
		# チェックは右下の外側に置き、色・持越の識別を隠さない。
		if _is_next:
			return
		var check: Vector2 = center + Vector2(radius * 0.75, radius * 0.75)
		draw_circle(check, 6.0, Color("#e6ce91"))
		draw_polyline(PackedVector2Array([check + Vector2(-3, 0), check + Vector2(-1, 2.5), check + Vector2(3, -2.5)]), Color("#1b2430"), 1.6, true)


# 強化の印：左下の小さな暗い丸に、攻撃強化は剣、防御強化は盾。元の色・持越の識別を隠さない大きさにする。
func _draw_enhancement_badge(center: Vector2, radius: float) -> void:
	var badge_radius: float = maxf(radius * 0.45, 5.0)
	var badge: Vector2 = center + Vector2(-radius * 0.75, radius * 0.75)
	draw_circle(badge, badge_radius, Color("#1b2430"))
	draw_arc(badge, badge_radius, 0, TAU, 20, Color("#e6ce91"), 1.0, true)
	var unit: float = badge_radius * 0.6
	if _enhancement == ManaEnhancement.ATTACK:
		draw_line(badge + Vector2(-unit * 0.8, unit * 0.8), badge + Vector2(unit * 0.8, -unit * 0.8), Color("#f1e6c6"), 1.6, true)
		draw_line(badge + Vector2(-unit * 0.6, -unit * 0.1), badge + Vector2(unit * 0.1, unit * 0.6), Color("#f1e6c6"), 1.4, true)
	else:
		var shield := PackedVector2Array([
			badge + Vector2(-unit * 0.8, -unit * 0.8), badge + Vector2(unit * 0.8, -unit * 0.8),
			badge + Vector2(unit * 0.8, unit * 0.1), badge + Vector2(0, unit), badge + Vector2(-unit * 0.8, unit * 0.1)])
		draw_colored_polygon(shield, Color("#f1e6c6"))


func _draw_star(center: Vector2, star_size: float, color: Color) -> void:
	var inner: float = star_size * 0.35
	var points := PackedVector2Array()
	for i in 8:
		var angle: float = PI / 4 * i - PI / 2
		var length: float = star_size if i % 2 == 0 else inner
		points.append(center + Vector2(cos(angle), sin(angle)) * length)
	draw_colored_polygon(points, color)
