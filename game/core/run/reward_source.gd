class_name RewardSource
extends RefCounted
## カード候補の出どころ。レア枠の確率・自流派の保証・候補にする通常カードの範囲が出どころごとに違う（M4-REWARD-001）。

enum {
	## 通常戦の勝利報酬。
	NORMAL_BATTLE,
	## エリート戦の勝利報酬。
	ELITE_BATTLE,
	## カード獲得イベント（指定した流派の通常候補が対象）。
	CARD_EVENT,
	## 行商人の商品（保証なし。購入・強化・リロールは M4-SHOP-001 で RunState が扱う）。
	MERCHANT,
}


static func is_defined(value: int) -> bool:
	return value >= NORMAL_BATTLE and value <= MERCHANT
