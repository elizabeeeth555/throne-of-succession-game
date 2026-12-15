class_name GameText
extends RefCounted
## 画面に出す短い語（流派・種類・色・マナ）。


static func style(value: int) -> String:
	match value:
		CardStyle.POWER:
			return "力"
		CardStyle.GUARD:
			return "護"
		CardStyle.TECHNIQUE:
			return "技"
		CardStyle.COMMON:
			return "共通"
	push_error("流派が不正です：%d" % value)
	return ""


## マスの種類（M4-MAP-001）。
static func node_kind(kind: int) -> String:
	match kind:
		MapNodeKind.NORMAL_BATTLE:
			return "通常戦"
		MapNodeKind.ELITE_BATTLE:
			return "エリート戦"
		MapNodeKind.KING_BATTLE:
			return "王戦"
		MapNodeKind.CARD_ACQUISITION:
			return "カード獲得"
		MapNodeKind.MANA_WORKSHOP:
			return "マナ工房"
		MapNodeKind.INSCRIPTION_WORKSHOP:
			return "刻印工房"
		MapNodeKind.MERCHANT:
			return "行商人"
		MapNodeKind.HEALING_SPRING:
			return "治癒の泉"
		MapNodeKind.KINGS_GATE:
			return "王門の支度場"
	push_error("マスの種類が不正です：%d" % kind)
	return ""


## マスの番号（例：「08」。王戦のマスは「王戦」）。
static func row(row_number: int) -> String:
	return "王戦" if row_number > RunMap.LAST_ROW else "%02d" % row_number


## ランの終わり方（M4-RUN-003。相打ちは敗北として扱い、相打ちであることを添える）。
static func outcome(value: int) -> String:
	match value:
		RunOutcome.VICTORY:
			return "勝利"
		RunOutcome.DEFEAT:
			return "敗北"
		RunOutcome.MUTUAL_DEFEAT:
			return "敗北（相打ち）"
		RunOutcome.RETIRED:
			return "リタイア"
	push_error("ランの終わり方が不正です：%d" % value)
	return ""


## プレイ時間（例：「0:12:34」。時間・分・秒で、1秒未満は切り捨て）。ticks は100ナノ秒単位の刻み。
static func play_time(ticks: int) -> String:
	var seconds: int = ticks / RunState.TICKS_PER_SECOND
	return "%d:%02d:%02d" % [seconds / 3600, (seconds / 60) % 60, seconds % 60]


static func card_kind(kind: int) -> String:
	match kind:
		CardKind.ATTACK:
			return "攻撃"
		CardKind.DEFENSE:
			return "防御"
		CardKind.SUPPORT:
			return "補助"
	push_error("カードの種類が不正です：%d" % kind)
	return ""


static func color(value: int) -> String:
	match value:
		ManaColor.RED:
			return "赤"
		ManaColor.BLUE:
			return "青"
		ManaColor.YELLOW:
			return "黄"
	push_error("マナの色が不正です：%d" % value)
	return ""


static func slot(value: int) -> String:
	match value:
		CostSlot.RED:
			return "赤"
		CostSlot.BLUE:
			return "青"
		CostSlot.YELLOW:
			return "黄"
		CostSlot.ANY:
			return "任意"
	push_error("コストの枠が不正です：%d" % value)
	return ""


## マナの種類（例：「赤」「赤（持越）」）。
static func mana_kind(kind: ManaKind) -> String:
	return "%s（持越）" % color(kind.color) if kind.is_carried else color(kind.color)


## マナ1個（例：「赤」「赤（持越）」）。
static func mana(value: Mana) -> String:
	return mana_kind(ManaKind.of(value))


## マナ1個とID（開発用の表示。例：「赤#3」「赤#3持」）。
static func mana_with_id(value: Mana) -> String:
	return "%s#%d%s" % [color(value.color), value.id, "持" if value.is_carried else ""]


## マナの並び（例：「赤・青」）。空なら「なし」。
static func mana_list(values: Array[Mana]) -> String:
	var names := PackedStringArray()
	for value in values:
		names.append(mana(value))
	return "・".join(names) if not names.is_empty() else "なし"


static func expiry(value: int) -> String:
	match value:
		PendingEffectExpiry.OWNER_NEXT_TURN_START:
			return "持ち主の次の自ターン開始まで"
		PendingEffectExpiry.NEXT_OPPONENT_TURN_END:
			return "直後の相手ターン終了まで"
		PendingEffectExpiry.OWNER_NEXT_TURN_END:
			return "持ち主の次の自ターン終了まで"
		PendingEffectExpiry.OWNER_TURN_END:
			return "持ち主の自ターン終了まで"
		PendingEffectExpiry.NEVER:
			return "戦闘の間ずっと"
	push_error("待機効果の期限が不正です：%d" % value)
	return ""


## 使用前の選択（ChoicePrompt）の見出し。
static func choice_prompt(kind: int) -> String:
	match kind:
		ChoicePromptKind.RETURN_PAID_RED:
			return "点火：返却する赤を選ぶ"
		ChoicePromptKind.DESTROY_ENEMY_POOL_MANA:
			return "剥奪：破壊する敵のマナを選ぶ"
	push_error("選択の種類が不正です：%d" % kind)
	return ""
