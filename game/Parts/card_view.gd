class_name CardView
extends Button
## 手札のカード1枚：名前・コスト・種類・絵・効果、使用済みか、使えるか。押せるのは使えるときだけ。
## 見た目と配置は CardView.tscn と Theme（型バリエーション CardAttack・CardDefense・CardSupport）、ここは表示内容と状態の反映だけ。
## 手札の同じカードには同じ部品を使い回し、show_card で内容だけ更新する。

const SCENE_PATH: String = "res://Parts/CardView.tscn"
## 使えないカードの薄さ（モックの used・unavailable）。値はシーンで決める。
@export_range(0.0, 1.0) var unavailable_alpha: float = 0.45
## コスト枠の玉の直径（部品 ManaOrb への指定）。
const _COST_ORB_DIAMETER: float = 16.0

@onready var _name_label: Label = %NameLabel
@onready var _cost_orbs: Control = %CostOrbs
@onready var _kind_label: Label = %KindLabel
@onready var _art: ArtFrame = %ArtFrame
@onready var _effect_label: Label = %EffectLabel
@onready var _used_label: Label = %UsedLabel
@onready var _uses_label: Label = %UsesLabel


static func create() -> CardView:
	return (load(SCENE_PATH) as PackedScene).instantiate() as CardView


## card は表示するカード。is_used はこの自ターンに使用済みか。
## is_playable は今使えるか（合法な支払いがあり、入力を受け付けている）。
## remaining_uses は戦闘中の残りの使用回数（戦闘シミュレーションの回数制だけ。0以上なら「残りN回」を出す。負なら出さない）。
## cost は今のコスト（HPで枠が減るカードなど。空なら印字コスト）。
## is_free ならこのターンコスト0（響き札・予約砲）で、コストの玉を出さない。
## note は効果の下に添える一言（手札の計算撃・三原色の現在のダメージ。空なら添えない）。
func show_card(card: CardInstance, is_used: bool, is_playable: bool, remaining_uses: int = -1, cost: Array[int] = [], note: String = "", is_free: bool = false) -> void:
	theme_type_variation = _variation(card.kind)
	disabled = not is_playable
	modulate.a = 1.0 if is_playable else unavailable_alpha
	_name_label.text = card.name
	_kind_label.text = GameText.card_kind(card.kind)
	var shown_cost: Array[int] = [] as Array[int] if is_free else (card.cost if cost.is_empty() else cost)
	ManaOrb.sync(_cost_orbs, shown_cost.size(), func(orb: ManaOrb, i: int) -> void: orb.show_slot(shown_cost[i], _COST_ORB_DIAMETER))
	_art.show_art(AssetIds.card_art(card.definition.id), "カード絵")
	_effect_label.text = PlayableText.describe(card) if note == "" else "%s\n%s" % [PlayableText.describe(card), note]
	_used_label.visible = is_used
	_uses_label.visible = remaining_uses >= 0
	_uses_label.text = "残り%d回" % remaining_uses


static func _variation(kind: int) -> StringName:
	match kind:
		CardKind.ATTACK:
			return &"CardAttack"
		CardKind.DEFENSE:
			return &"CardDefense"
		CardKind.SUPPORT:
			return &"CardSupport"
	push_error("カードの種類が不正です：%d" % kind)
	return &"CardAttack"
