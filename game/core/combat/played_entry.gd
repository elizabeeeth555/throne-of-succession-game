class_name PlayedEntry
extends BattleLogEntry
## 陣営がカード・固有行動を使った。

## 使った陣営。
var side: int
## 使ったもの。
var used: Playable
## 支払った実マナ（印字コストの左から右の順）。
var paid: Array[Mana]
## 実際に払った色（paid と同じ並び。白マナは指定した1色）。
var paid_colors: Array[int]
## 本体の解決で適用した直接ダメージの結果（適用した順。PlayRecord.body_damage と同じ）。直接ダメージを与えない使用なら空。
var body_damage: Array[DamageResult]


func _init(p_side: int, p_used: Playable, p_paid: Array[Mana], p_body_damage: Array[DamageResult], p_paid_colors: Array[int] = []) -> void:
	side = p_side
	used = p_used
	paid = p_paid
	paid_colors = p_paid_colors
	body_damage = p_body_damage
