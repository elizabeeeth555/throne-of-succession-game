class_name CardDetail
extends PanelContainer
## カードの拡大詳細（M4-UI-001：名称・コスト・絵・効果。全カード同じ幅・高さで、モックの 252×336 を参考寸法にする）。
## 分岐術は効果を枝ごとの行で出し、払う色に対応する枝を強調する（show_branch）。別の効果集計欄は持たない。
## 見た目と配置は CardDetail.tscn と Theme、ここは表示内容の反映だけ。

const SCENE_PATH: String = "res://Parts/CardDetail.tscn"
const _COST_ORB_DIAMETER: float = 18.0
const _BRANCH: StringName = &"PlayBranchLabel"
const _BRANCH_ACTIVE: StringName = &"PlayBranchActiveLabel"

@onready var _name_label: Label = %NameLabel
@onready var _cost_orbs: Control = %CostOrbs
@onready var _kind_label: Label = %KindLabel
@onready var _art: ArtFrame = %ArtFrame
@onready var _effect_label: Label = %EffectLabel
@onready var _branch_list: Control = %BranchList


static func create() -> CardDetail:
	return (load(SCENE_PATH) as PackedScene).instantiate() as CardDetail


## card の詳細を出す。分岐術なら効果を枝ごとの行で出す（強調は show_branch で決める）。
## cost は今のコスト（HPで枠が減るカードなど。空なら印字コスト）。
## is_free ならこのターンコスト0（響き札・予約砲）で、コストの玉を出さない。
func show_card(card: CardInstance, cost: Array[int] = [], is_free: bool = false) -> void:
	_name_label.text = card.name
	_kind_label.text = "%s・%s" % [GameText.card_kind(card.kind), GameText.style(card.style)]
	var shown_cost: Array[int] = [] as Array[int] if is_free else (card.cost if cost.is_empty() else cost)
	ManaOrb.sync(_cost_orbs, shown_cost.size(), func(orb: ManaOrb, i: int) -> void: orb.show_slot(shown_cost[i], _COST_ORB_DIAMETER))
	_art.show_art(AssetIds.card_art(card.definition.id), "カード絵")
	var lines := PlayableText.branch_lines(card)
	_effect_label.visible = lines.is_empty()
	_effect_label.text = PlayableText.describe(card, true) if lines.is_empty() else ""
	_branch_list.visible = not lines.is_empty()
	var labels := _branch_list.get_children()
	for i in mini(lines.size(), labels.size()):
		(labels[i] as Label).text = lines[i]
	show_branch(-1)


## 分岐術の、払う色（ManaColor）に対応する枝を強調する。-1 なら（まだ払う色が決まっていない）どれも強調しない。
func show_branch(color: int) -> void:
	var labels := _branch_list.get_children()
	for i in labels.size():
		var active: bool = i < PlayableText.BRANCH_COLORS.size() and PlayableText.BRANCH_COLORS[i] == color
		(labels[i] as Label).theme_type_variation = _BRANCH_ACTIVE if active else _BRANCH


## 強調している枝の行の番号（赤・青・黄の順）。なければ -1。テストと表示の確認に使う。
func active_branch_index() -> int:
	var labels := _branch_list.get_children()
	for i in labels.size():
		if (labels[i] as Label).theme_type_variation == _BRANCH_ACTIVE:
			return i
	return -1
