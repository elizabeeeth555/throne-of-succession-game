class_name ShopRules
extends RefCounted
## 行商人の価格と回数の決まり（M4-SHOP-001）。ゲームの中身には依存しない。

## カードの購入価格（通常・レア共通）。
const BUY_PRICE: int = 45
## 通常カードの強化価格。
const UPGRADE_PRICE: int = 35
## レアカードの（特殊）強化価格。
const RARE_UPGRADE_PRICE: int = 50
## 全3枠を購入した後の補充の価格。
const REFILL_PRICE: int = 10
## 商品の枠数。
const SLOTS: int = 3


## 有料のリロールの n 回目（n=1,2,…）の価格：10＋5×n×(n−1)÷2（10/15/25/40…）。n が1未満なら0。
static func paid_reroll_price(n: int) -> int:
	if n < 1:
		return 0
	@warning_ignore("integer_division")
	return 10 + 5 * n * (n - 1) / 2


## 次のリロールの価格。ラン最初の1回は無料（0）、以後は有料回数 paid_count の次（n = paid_count＋1）の価格。
static func next_reroll_price(free_used: bool, paid_count: int) -> int:
	if not free_used:
		return 0
	return paid_reroll_price(paid_count + 1)
