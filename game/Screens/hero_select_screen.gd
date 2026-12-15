class_name HeroSelectScreen
extends Control
## 英雄選択（M4-RUN-001）：力・護・技の各1人の候補（立ち絵・流派・名前・初期固有カード・初期刻印）と、共通の初期構成。見た目と配置は HeroSelectScreen.tscn、ここは状態の反映と入力だけ。
## 候補と選択の決まりは core（HeroSelection）が持ち、ここは表示と入力だけを扱う。「冒険を始める」は未選択では押せず、押したら追加確認なしで確定する。

const SCENE_PATH: String = "res://Screens/HeroSelectScreen.tscn"
## 共通の初期構成の袋の玉の直径（部品 ManaOrb への指定）。
const _BAG_ORB_DIAMETER: float = 11.0

# 流派（CardStyle）→ HeroCandidateCard
var _cards: Dictionary = {}
var _selection: HeroSelection = null
var _on_start: Callable = Callable()
var _acted: bool = false

@onready var _candidate_row: HBoxContainer = %CandidateRow
@onready var _common_hp_label: Label = %CommonHpLabel
@onready var _red_bag: HBoxContainer = %RedBag
@onready var _blue_bag: HBoxContainer = %BlueBag
@onready var _yellow_bag: HBoxContainer = %YellowBag
@onready var _start_button: Button = %StartButton


## selection は候補と今の選択。on_start は「冒険を始める」を押したときに、選んだ英雄（Hero）で1回だけ呼ぶ。
static func create(selection: HeroSelection, on_start: Callable) -> HeroSelectScreen:
	if selection == null:
		push_error("英雄選択の候補が指定されていません。")
		return null
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as HeroSelectScreen
	screen._selection = selection
	screen._on_start = on_start
	return screen


func _ready() -> void:
	for hero: Hero in _selection.candidates:
		var card := HeroCandidateCard.create(hero)
		card.pressed.connect(_toggle.bind(hero.style))
		_cards[hero.style] = card
		_candidate_row.add_child(card)

	# 3人に共通の初期構成（M4-RUN-001：HP40・共通カード4枚・袋は赤3青3黄3）。袋の玉は色ごとの欄の先頭に置く。
	_common_hp_label.text = "共通：HP %d" % RunState.MAX_HP
	_add_bag_orb(_red_bag, ManaColor.RED)
	_add_bag_orb(_blue_bag, ManaColor.BLUE)
	_add_bag_orb(_yellow_bag, ManaColor.YELLOW)

	_start_button.pressed.connect(_on_start_pressed)
	_update_selection()


func _add_bag_orb(bag: HBoxContainer, color: int) -> void:
	bag.add_child(ManaOrb.for_bag(color, _BAG_ORB_DIAMETER, false))
	bag.move_child(bag.get_child(bag.get_child_count() - 1), 0)


func _on_start_pressed() -> void:
	# 二重に押されても、開始は1回だけにする。
	if _selection.can_confirm() and not _acted:
		_acted = true
		_start_button.disabled = true
		_on_start.call(_selection.confirm())


func _toggle(style: int) -> void:
	if _acted:
		return

	_selection.toggle(style)
	_update_selection()


func _update_selection() -> void:
	for style in _cards:
		var card: HeroCandidateCard = _cards[style]
		card.set_selected(_selection.selected != null and _selection.selected.style == style)

	_start_button.disabled = not _selection.can_confirm() or _acted
