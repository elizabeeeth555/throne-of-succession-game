class_name CombatantSetup
extends RefCounted
## 戦闘開始時の陣営の条件。値は陣営ごとに呼び出し側（英雄の構成・敵の定義・テスト）が決める。

## 初期HP。
var hp: int
## 使えるもの。英雄・王は常時保持する手札のカード、通常敵・エリートは固有行動。
var playables: Array[Playable]
## マナ袋の初期構成兼補充用構成。
var bag_composition: Array[int]
## 自ターン開始時に袋から引く個数（抽選数）。
var draw_count: int
## 自ターン終了時にマナプールへ保存できる最大個数（プール上限）。
var max_pool_size: int
## 陣営の特性（王の号令など）。持たなければ空。
var traits: Array[CombatantTrait]
## マナ袋の抽選順（順列）を公開するか。敵はtrue。英雄は残数だけの公開なのでfalse。
var reveal_bag_sequence: bool
## 陣営の刻印（各自ターン最大1回、カード・固有行動の解決の最後に判定する）。持たなければ null。
var inscription: CombatInscription


func _init(
	p_hp: int = 1,
	p_playables: Array[Playable] = [],
	p_bag_composition: Array[int] = [],
	p_draw_count: int = 1,
	p_max_pool_size: int = 0,
	p_traits: Array[CombatantTrait] = [],
	p_reveal_bag_sequence: bool = false,
	p_inscription: CombatInscription = null,
) -> void:
	hp = p_hp
	playables = p_playables
	bag_composition = p_bag_composition
	draw_count = p_draw_count
	max_pool_size = p_max_pool_size
	traits = p_traits
	reveal_bag_sequence = p_reveal_bag_sequence
	inscription = p_inscription


## 同じ値の別の条件を作る（配列は写す）。
func copy() -> CombatantSetup:
	return CombatantSetup.new(hp, playables.duplicate(), bag_composition.duplicate(), draw_count, max_pool_size, traits.duplicate(), reveal_bag_sequence, inscription)
