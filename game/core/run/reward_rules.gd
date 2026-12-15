class_name RewardRules
extends RefCounted
## 報酬・カード獲得の決まり（M4-REWARD-001）：通貨・枚数の上限・カード候補の抽選。ゲームの中身には依存せず、母集団（RewardPool）を渡して使う。

## 勝利報酬の通貨。
const NORMAL_GOLD: int = 20
const ELITE_GOLD: int = 35
## 提示する候補の枠数。
const SLOTS: int = 3
## 所持できるカードの合計（戦闘デッキ＋控え）。
const MAX_CARDS: int = 9
## 同名カードを所持できる枚数（デッキと控えの合計）。
const MAX_SAME_NAME: int = 2

# 出どころごとの、枠ごとのレア確率（%）。
const _RARE_PERCENT: Dictionary = {
	RewardSource.NORMAL_BATTLE: [1, 1, 1],
	RewardSource.ELITE_BATTLE: [60, 1, 1],
	RewardSource.CARD_EVENT: [5, 5, 5],
	RewardSource.MERCHANT: [2, 2, 2],
}


## 戦闘の勝利で受け取る通貨。通常戦・エリート戦以外（王戦など）は0。
static func gold_for(kind: int) -> int:
	match kind:
		MapNodeKind.NORMAL_BATTLE:
			return NORMAL_GOLD
		MapNodeKind.ELITE_BATTLE:
			return ELITE_GOLD
	return 0


## 戦闘のマスの種類から勝利報酬の出どころ（RewardSource）。報酬のないマスなら -1。
static func source_for(kind: int) -> int:
	match kind:
		MapNodeKind.NORMAL_BATTLE:
			return RewardSource.NORMAL_BATTLE
		MapNodeKind.ELITE_BATTLE:
			return RewardSource.ELITE_BATTLE
	return -1


## 出どころごとの、枠ごとのレア確率（%）。
static func rare_percents(source: int) -> Array:
	return _RARE_PERCENT[source]


## カード候補を抽選して、提示順の種類IDを返す（候補が足りなければ SLOTS より少ない）。
## owned は所持している全カード（デッキと控え）の種類ID、style は通常戦・エリートでは英雄の流派（自流派の保証）、
## カード獲得イベントでは指定した流派（通常候補の対象）。行商人では使わない。
##
## 1. 各枠のレア判定（確率は出どころごと）。レア枠は全流派のレアから等確率。
## 2. 通常戦・エリートでは、通常枠のうち先頭の1枠に、合法な自流派の通常候補があればその中から等確率で保証する。
## 3. 残りの通常枠は、合法な通常候補から等確率（通常戦・エリート・行商人は全流派、カード獲得イベントは指定流派だけ）。
## 4. それでも埋まらない枠（レアが尽きた枠を含む）は、残りの合法候補（全流派の通常・レア）から等確率で補う。それも尽きたら提示数を減らす。
## 「合法」は、同名を MAX_SAME_NAME 枚所持済みでなく、この提示の中で重複しないこと（母集団が初期専用を含まない前提）。
## count は提示する枠数（既定は SLOTS。行商人のリロールで未購入枠だけを引き直すときは、その枠数。枠ごとのレア確率は先頭から count 個分を使う）。
static func draw_candidates(source: int, pool: RewardPool, owned: Array[String], style: int, random: RandomSource, count: int = SLOTS) -> Array[String]:
	var slots: Array[String] = []
	var is_rare: Array[bool] = []
	var percents: Array = rare_percents(source)
	for i in count:
		slots.append("")
		is_rare.append(random.next_below(100) < percents[i])

	for i in count:
		if is_rare[i]:
			_fill(slots, i, pool.rares(), owned, random)

	var guaranteed: bool = source == RewardSource.NORMAL_BATTLE or source == RewardSource.ELITE_BATTLE
	if guaranteed:
		for i in count:
			if not is_rare[i]:
				_fill(slots, i, pool.commons_of(style), owned, random)
				break

	var scope: Array[String] = pool.commons_of(style) if source == RewardSource.CARD_EVENT else pool.all_commons()
	for i in count:
		if slots[i] == "":
			_fill(slots, i, scope, owned, random)

	var fallback: Array[String] = pool.all_commons() + pool.rares()
	for i in count:
		if slots[i] == "":
			_fill(slots, i, fallback, owned, random)

	var offer: Array[String] = []
	for id in slots:
		if id != "":
			offer.append(id)
	return offer


## 所持枚数が上限の同名カードか。
static func is_owned_up_to_limit(id: String, owned: Array[String]) -> bool:
	return owned.count(id) >= MAX_SAME_NAME


# 枠 index に、候補のうち合法なものから等確率で1つ入れる（合法な候補がなければ何もしない）。
static func _fill(slots: Array[String], index: int, candidates: Array[String], owned: Array[String], random: RandomSource) -> void:
	var legal: Array[String] = []
	for id in candidates:
		if not is_owned_up_to_limit(id, owned) and not slots.has(id):
			legal.append(id)
	if not legal.is_empty():
		slots[index] = legal[random.next_below(legal.size())]
