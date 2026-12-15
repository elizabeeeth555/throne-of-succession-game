class_name OutgoingModification
extends RefCounted
## 待機効果1つによる、出す値の修正。値の修正と「この待機効果を消費するか」は別々に返す。
## 計算の順番は「倍率強化を先に計算し加算型を後に適用」：基礎値に倍率をかけ（端数は切り捨て）、その後で加算を足す。

## 加算の段で足す量。
var addition: int
## この値を出したことで消費するか。
var consume: bool
## 倍率の段でかける倍率（百分率。150 なら1.5倍）。倍率で修正しないなら null。
var multiplier_percent: Variant
## 通常ダメージのうち、バリアに吸収されずにHPへ通す量を増やす（穿孔）。総量は増やさない。
var piercing: int
## 加算の後に引く量（牽制）。結果は0未満にならない。
var reduction: int


func _init(p_addition: int = 0, p_consume: bool = false, p_multiplier_percent: Variant = null, p_piercing: int = 0, p_reduction: int = 0) -> void:
	addition = p_addition
	consume = p_consume
	multiplier_percent = p_multiplier_percent
	piercing = p_piercing
	reduction = p_reduction


## 修正も消費もしない。
static func none() -> OutgoingModification:
	return OutgoingModification.new()
