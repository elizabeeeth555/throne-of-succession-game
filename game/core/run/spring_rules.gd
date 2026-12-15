class_name SpringRules
extends RefCounted
## 治癒の泉の価格と回復量の決まり（M4-SHOP-002）。ゲームの中身には依存しない。

## 入場時の無料回復量。
const FREE_HEAL: int = 6
## 有料回復1回の回復量。
const PAID_HEAL: int = 5


## 有料回復の n 回目（n=1,2,…。ラン全体で数える）の価格：20＋5×(n−1)×(n＋2)÷2（20/30/45/65…）。n が1未満なら0。
static func paid_heal_price(n: int) -> int:
	if n < 1:
		return 0
	@warning_ignore("integer_division")
	return 20 + 5 * (n - 1) * (n + 2) / 2


## 次の有料回復の価格。有料回数 paid_count の次（n = paid_count＋1）の価格。
static func next_paid_heal_price(paid_count: int) -> int:
	return paid_heal_price(paid_count + 1)
