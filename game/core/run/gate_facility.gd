class_name GateFacility
extends RefCounted
## 王門の支度場（M4-SHOP-003）で今いる施設。保存しない（王門の中は保存地点ではない）。

enum {
	## 王門の広間（施設を選ぶ画面）にいる。王門でないときも NONE。
	NONE,
	## 行商人（M4-SHOP-001）の中。
	MERCHANT,
	## 治癒の泉（M4-SHOP-002）の中。
	SPRING,
}
