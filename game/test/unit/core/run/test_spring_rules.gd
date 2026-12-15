extends GutTest
## 治癒の泉の価格式（M4-SHOP-002）：有料回復の n 回目は 20＋5×(n−1)×(n＋2)÷2。

func test_the_paid_heal_price_follows_the_formula(n: int = use_parameters([1, 2, 3, 4, 5, 6])) -> void:
	var expected: Dictionary = {1: 20, 2: 30, 3: 45, 4: 65, 5: 90, 6: 120}

	assert_eq(SpringRules.paid_heal_price(n), expected[n])


func test_the_price_before_the_first_heal_is_zero() -> void:
	assert_eq(SpringRules.paid_heal_price(0), 0)
	assert_eq(SpringRules.paid_heal_price(-3), 0)


func test_the_next_price_is_the_one_after_the_paid_count() -> void:
	assert_eq(SpringRules.next_paid_heal_price(0), 20)
	assert_eq(SpringRules.next_paid_heal_price(3), 65)
