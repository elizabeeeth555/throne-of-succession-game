class_name ShopOffer
extends RefCounted
## 行商人（M4-SHOP-001）の今の商品。3枠で、各枠はカードの種類IDか空（購入済み・候補不足）。
## 保存しない（店内は保存地点ではない。リロール回数・無料リロール状態だけをラン全体で RunState が持つ）。

## 各枠のカードの種類ID。空文字は空の枠。RunState の操作だけが書き換える。
var slots: Array[String] = ["", "", ""]
## 各枠を購入済みか。購入済みの枠はリロールの対象外で、空のまま残る。
var purchased: Array[bool] = [false, false, false]


## 未購入の枠の番号（昇順）。
func open_slots() -> Array[int]:
	var open: Array[int] = []
	for i in slots.size():
		if not purchased[i]:
			open.append(i)
	return open


## 全枠を購入済みか（補充ができる状態）。
func is_sold_out() -> bool:
	return open_slots().is_empty()
