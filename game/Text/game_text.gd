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


## マップのマスに出す仮アイコン（1文字。M4-MAP-002：マスはアイコン中心で、名称は選択時の詳細に出す）。
static func node_icon(kind: int) -> String:
	match kind:
		MapNodeKind.NORMAL_BATTLE:
			return "戦"
		MapNodeKind.ELITE_BATTLE:
			return "強"
		MapNodeKind.KING_BATTLE:
			return "王"
		MapNodeKind.CARD_ACQUISITION:
			return "札"
		MapNodeKind.MANA_WORKSHOP:
			return "魔"
		MapNodeKind.INSCRIPTION_WORKSHOP:
			return "刻"
		MapNodeKind.MERCHANT:
			return "商"
		MapNodeKind.HEALING_SPRING:
			return "泉"
		MapNodeKind.KINGS_GATE:
			return "門"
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
		ManaColor.WHITE:
			return "白"
		ManaColor.BOMB:
			return "爆弾"
	push_error("マナの色が不正です：%d" % value)
	return ""


## マナの強化（例：「攻撃強化」。強化なしは空文字）。
static func enhancement(value: int) -> String:
	match value:
		ManaEnhancement.NONE:
			return ""
		ManaEnhancement.ATTACK:
			return "攻撃強化"
		ManaEnhancement.DEFENSE:
			return "防御強化"
	push_error("マナの強化が不正です：%d" % value)
	return ""


## 袋の個体1個（トークン）の表示名（例：「赤」「白（元：赤）」「爆弾」「青・攻撃強化」）。
static func token(value: int) -> String:
	var text: String = color(BagToken.face(value))
	if not BagToken.is_normal(value) and not BagToken.is_bomb(value):
		text = "%s（元：%s）" % [text, color(BagToken.origin_color(value))]
	elif BagToken.is_strong_bomb(value):
		text = "強い爆弾"
	var enhanced: String = enhancement(BagToken.enhancement(value))
	return text if enhanced == "" else "%s・%s" % [text, enhanced]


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
## 白は「白→赤」のように、払う色を添える。強化は「・攻撃強化」を添える。
static func mana_kind(kind: ManaKind) -> String:
	if kind.substitute != SubstitutePayment.NONE:
		return "%sで払う（%s%d）" % [SubstitutePayment.to_name(kind.substitute), SubstitutePayment.to_name(kind.substitute), SubstitutePayment.AMOUNT]
	var text: String = color(kind.color)
	# 白、または彩換で任意の色として払う実マナは、「→払う色」を添える。
	if kind.paid_as != kind.color:
		text = "%s→%s" % [text, color(kind.paid_as)]
	var enhanced: String = enhancement(kind.enhancement)
	if enhanced != "":
		text = "%s・%s" % [text, enhanced]
	return "%s（持越）" % text if kind.is_carried else text


## マナ1個（例：「赤」「赤（持越）」）。
static func mana(value: Mana) -> String:
	return mana_kind(ManaKind.of(value))


## マナ1個とID（開発用の表示。例：「赤#3」「赤#3持」）。
static func mana_with_id(value: Mana) -> String:
	var mark: String = "" if value.enhancement == ManaEnhancement.NONE else ("攻" if value.enhancement == ManaEnhancement.ATTACK else "防")
	return "%s#%d%s%s" % [color(value.color), value.id, "持" if value.is_carried else "", mark]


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
		ChoicePromptKind.REORGANIZE_BAG_MANA:
			return "再編：袋から提示された個体を1個選ぶ"
		ChoicePromptKind.RETUNE_MANA:
			return "調律：色を変える未使用のマナを選ぶ"
		ChoicePromptKind.RETURN_PAID_MANA:
			return "還流（刻印）：返却する支払い済みのマナを選ぶ"
		ChoicePromptKind.REORDER_DECK_TOP:
			return "整列：デッキの上から置く順に押す（押した順が上から）"
		ChoicePromptKind.SEND_USED_TO_BOTTOM:
			return "底送り：デッキの底へ送る使用済みを1枚選ぶ"
		ChoicePromptKind.SEARCH_DECK:
			return "サーチ：デッキから手札に入れるカードを選ぶ"
	push_error("選択の種類が不正です：%d" % kind)
	return ""


## 色も選ぶ選択の、変える色の見出し。
static func choice_prompt_color(kind: int) -> String:
	match kind:
		ChoicePromptKind.REORGANIZE_BAG_MANA:
			return "再編：変える色を選ぶ（通常色は別の色へ）"
		ChoicePromptKind.RETUNE_MANA:
			return "調律：変える色を選ぶ"
	push_error("選択の種類が不正です：%d" % kind)
	return ""


## 調律の特殊強化で、引く色の見出し。
static func choice_prompt_draw_color() -> String:
	return "調律＋：追加で引く色を選ぶ（袋にある色だけ）"
