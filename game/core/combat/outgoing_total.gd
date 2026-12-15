class_name OutgoingTotal
extends RefCounted
## 出す値1件への、待機効果の修正の合計。計算の順番は「倍率強化を先に計算し加算型を後に適用」：
## 基礎値に倍率を待機効果を付けた順に1つずつかけ（それぞれ端数は切り捨て）、その後で加算の合計を足す。

## 倍率の段でかける倍率（百分率）。付けた順。
var multiplier_percents: Array[int]
## 加算の段で足す量の合計。
var addition: int
## 通常ダメージのうち、バリアに吸収されずにHPへ通す量への加算の合計。
var piercing: int
## 加算の後に引く量の合計。
var reduction: int


func _init(p_multiplier_percents: Array[int] = [], p_addition: int = 0, p_piercing: int = 0, p_reduction: int = 0) -> void:
	multiplier_percents = p_multiplier_percents
	addition = p_addition
	piercing = p_piercing
	reduction = p_reduction


## 基礎値に修正を適用した値。
func apply(base_amount: int) -> int:
	if base_amount < 0:
		push_error("基礎値が負です：%d" % base_amount)
		return 0
	var amount: int = base_amount
	for percent in multiplier_percents:
		@warning_ignore("integer_division")
		amount = amount * percent / 100
	return maxi(0, amount + addition - reduction)
