class_name SimCardEffect
extends CardEffect
## 3流派プール検証（M4-SIM-002）のカード効果。シミュレーション専用で、本編のカードには使わない。
## 数値・条件・キーワードをパラメータで持ち、1つの解決の流れで順に処理する：
## 使用前の条件の判定 → 自傷 → バリア消費 → バリア獲得（倍化）→ 反撃値 → ダメージ（吸収・粉砕）→ 回復 → 追加抽選 → 結界連鎖 → 爆弾化 → 白化 → 列の操作（入替・整列・底送り・再演・サーチ）。
## 強化は本節の対象外なので、強化済みかは見ない。
## カード面の文は SPEC の効果の表の文をそのまま持つ（数値をパラメータからは作らない）。キーワードの説明は、立てているキーワードから詳細の文（detail_text）に添える。
## 列の操作の受け手（反転・連環・三枚読み・巡り札・出戻り・響き札・予約砲）は、デッキ・手札にある間のこのカード自身の効果として、CardEffect の受け手のフックで反応する。
## 色数条件（計算撃・三原色）は、使用済みの数える色（CardColumn.used_colors）で判定する。

## ダメージを増やす条件。USED_TWO_COLORS・USED_THREE_COLORS は使用済みが2色以上・赤青黄そろい（M4-SIM-002 の色数条件）。
enum Condition { NONE, HP_LOST, OTHER_CARD_HIT_HP, BARRIER_BROKEN, BARRIER_GAINED, USED_TWO_COLORS, USED_THREE_COLORS }

## カード面の短い文（SPEC の効果の表の文）。
var text: String = ""
## 使用後に使い切り（使用済みにもデッキにも戻らず戦闘から外れる）か。
var exhausts: bool = false

## 敵へ与える直接ダメージ。
var damage: int = 0
## 条件を満たしたときのダメージ（-1なら条件によるダメージの変化なし）。
var damage_if: int = -1
## 条件を満たしたときの回復量（-1なら条件による回復の変化なし）。
var heal_if: int = -1
var condition: int = Condition.NONE
## 自分が得るバリア。
var barrier: int = 0
## 自分が得る回復量。
var heal: int = 0
## 自分が受けるダメージ（バリア無視）。
var self_damage: int = 0
## 現在のバリアの半分（切り捨て）をダメージに足す。
var damage_adds_half_barrier: bool = false
## このカードで得たバリアの数値分をダメージにする（結界刺撃）。damage は使わない。
var damage_equals_barrier_gained: bool = false
## 現在のバリアを2倍にする（得るバリアは現在のバリア分）。
var doubles_barrier: bool = false
## 使用時に消費するバリア（現在のバリアがこれ未満なら使用不可）。
var spend_barrier: int = 0
## 得たバリア分の反撃値を得る（反撃）。
var counter: bool = false
## 追加抽選の個数。
var extra_draw: int = 0
## バリアを消費したら追加抽選1（結界連鎖）。
var chain_draw: bool = false
## バリア無視（貫通）。
var piercing: bool = false
## 与えたHPダメージの半分（切り捨て）を回復（吸収）。
var absorb: bool = false
## 敵バリアを割り切ったら敵の袋マナ1個をランダム破壊（粉砕）。
var crush: bool = false
## 敵の袋のマナ1個を爆弾にする（爆撃。同時保有上限・置ける個体がなければ使用不可）。
var places_bomb: bool = false
## 代償で払える方式（SubstitutePayment）。
var substitute: int = SubstitutePayment.NONE
## 自HPがこの値以下ならコストを減らす（0なら減らさない）と、減らす枠の数（右の枠から）。
var cost_reduction_hp: int = 0
var cost_reduction_slots: int = 0
## 条件を満たしたときだけ自分の袋の通常色1個を白にする（三原色。満たさなければ不発）。
var whitens_when_met: bool = false
## このターン転位したカード1枚につき加えるダメージ（転位出口）。
var damage_per_shifted_card: int = 0

# --- 列の操作（使用時） ---
## 入替：デッキ最上と最下を入れ替える。
var swap_ends: bool = false
## 整列：デッキの上N枚を、選んだ順に並べ替える（0なら整列しない）。
var reorder_top: int = 0
## 底送り：使用済みの1枚（選択）をデッキの底へ送る。
var send_to_bottom: bool = false
## 再演：使用済みを全て、使用した順の逆順でデッキトップへ送る。
var replay: bool = false
## サーチ：デッキから好きなN枚（選択）を手札へ入れる（0ならしない）。
var search: int = 0

# --- 受け手（このカード自身がデッキ・手札にある間の反応） ---
## 転位した時に得るバリアと、引く追加抽選の個数。
var shifted_barrier: int = 0
var shifted_draw: int = 0
## 使用済みからデッキへ戻った時に得るバリアと、引く追加抽選の個数。
var returned_barrier: int = 0
var returned_draw: int = 0
## デッキトップから外れた時、手札に戻り、追加抽選を引く個数（連環）。
var left_top_returns: bool = false
var left_top_draw: int = 0
## 手札にある間に追加抽選があったらそのターンコスト0（響き札）。
var free_after_extra_draw: bool = false
## ターン開始時にデッキトップならそのターンコスト0（予約砲）。
var free_at_top_on_turn_start: bool = false


## パラメータを辞書で渡して作る（キーはこのクラスの変数名）。存在しない変数名・型の違いは push_error して null。
static func create(p_text: String, params: Dictionary = {}) -> SimCardEffect:
	var effect := SimCardEffect.new()
	effect.text = p_text
	for key: String in params:
		if not (key in effect):
			push_error("SimCardEffect に %s という項目はありません。" % key)
			return null
		effect.set(key, params[key])
	return effect


func find_error(usage: Usage) -> String:
	# 選択を求めない状態で選択が付いていたら不正（求める選択の検証は共通の判定が行う）。
	if usage.choice != null and choice_prompt(usage) == null:
		return "選択を受け付けません。"
	if spend_barrier > 0 and usage.user.barrier < spend_barrier:
		return "バリアが%d未満では使えません。" % spend_barrier
	if places_bomb:
		return usage.opponent.bag.bomb_placement_error()
	return ""


func resolve(usage: Usage, context: EffectContext) -> void:
	var user: Combatant = usage.user
	var met: bool = _condition_met(user)
	var enemy_barrier_before: int = usage.opponent.barrier

	if self_damage > 0:
		context.lose_own_hp(self_damage)
	var spent: bool = false
	if spend_barrier > 0:
		context.spend_barrier(spend_barrier)
		spent = true

	var gained: int = 0
	if barrier > 0:
		gained = context.gain_barrier(barrier)
	if doubles_barrier and user.barrier > 0:
		gained = context.gain_barrier(user.barrier)
	if counter and gained > 0:
		context.gain_counter(gained)

	var amount: int = damage_if if met and damage_if >= 0 else damage
	if damage_per_shifted_card > 0 and user.column != null:
		amount += damage_per_shifted_card * user.column.shifted_count()
	if damage_adds_half_barrier:
		amount += _half(user.barrier)
	if damage_equals_barrier_gained:
		amount = gained
	if amount > 0:
		var mitigation: int = DamageMitigation.IGNORE_BARRIER if piercing else DamageMitigation.NORMAL
		var result: DamageResult = context.deal_damage(amount, DamageOrigin.DIRECT, mitigation)
		if absorb:
			context.heal_self(_half(result.hp_damage))
		if crush and enemy_barrier_before > 0 and usage.opponent.barrier == 0:
			context.destroy_opponent_bag_mana()

	var healed: int = heal_if if met and heal_if >= 0 else heal
	if healed > 0:
		context.heal_self(healed)
	for i in extra_draw:
		context.draw_mana()
	if chain_draw and spent:
		context.draw_mana()
	if places_bomb:
		# 爆撃は爆発のダメージを強い爆弾（8）にそろえる。
		context.place_bomb_in_opponent_bag(true)
	if whitens_when_met and met:
		# 三原色の白は通常版（次の補充で解除）。強化は M4-SIM-002 の対象外。
		context.whiten_own_bag(false)
	_resolve_column(usage, context)


# 列の操作（使用時）。選択（整列の並び・底送りのカード・サーチのカード）は使用前に選ばれている。
func _resolve_column(usage: Usage, context: EffectContext) -> void:
	var column: CardColumn = usage.user.column
	if column == null:
		return
	if swap_ends:
		context.column_swap_ends()
	if reorder_top > 0 and usage.choice != null:
		context.column_reorder_top(reorder_top, usage.choice)
	if send_to_bottom and usage.choice != null:
		context.column_send_to_bottom(usage.choice[0])
	if replay:
		context.column_replay()
	if search > 0:
		context.column_search(usage.choice if usage.choice != null else _search_pool(column))


# サーチ：選択が要らないとき（デッキが選ぶ枚数以下）は、デッキの全カード。
func _search_pool(column: CardColumn) -> Array:
	var keys: Array = []
	for card in column.deck_cards():
		keys.append(card.key)
	return keys


## 求める選択（整列の並び・底送りのカード・サーチのカード）。選ぶものがなければ null。
func choice_prompt(usage: Usage) -> ChoicePrompt:
	var column: CardColumn = usage.user.column
	if column == null:
		return null
	if reorder_top > 0:
		var count: int = mini(reorder_top, column.deck_size())
		if count >= 2:
			return CardChoicePrompt.new(ChoicePromptKind.REORDER_DECK_TOP, column.upcoming(count), count, true)
	if send_to_bottom:
		var used: Array[Playable] = column.used_cards()
		if not used.is_empty():
			return CardChoicePrompt.new(ChoicePromptKind.SEND_USED_TO_BOTTOM, used, 1, false)
	if search > 0 and column.deck_size() > search:
		return CardChoicePrompt.new(ChoicePromptKind.SEARCH_DECK, column.deck_cards(), search, false)
	return null


## 手札にあるときの、今の状態での効果の数値（色数条件のカードだけ。計算撃は「現在Nダメージ」、三原色は「現在15ダメージ」または「現在は不発」）。
## 条件のないカード・列がない戦闘では空。
func current_note(user: Combatant) -> String:
	if condition != Condition.USED_TWO_COLORS and condition != Condition.USED_THREE_COLORS:
		return ""
	if user.column == null:
		return ""
	if _condition_met(user):
		return "現在：%dダメージ" % damage_if
	return "現在：%dダメージ" % damage if damage > 0 else "現在：不発"


## 列の操作の受け手。
func on_shifted(context: ColumnReceiverContext, _card: Playable) -> void:
	if shifted_barrier > 0:
		context.gain_barrier(shifted_barrier)
	for i in shifted_draw:
		context.draw_mana()


func on_returned_from_used(context: ColumnReceiverContext, _card: Playable) -> void:
	if returned_barrier > 0:
		context.gain_barrier(returned_barrier)
	for i in returned_draw:
		context.draw_mana()


func on_left_deck_top(context: ColumnReceiverContext, card: Playable) -> void:
	if not left_top_returns:
		return
	if context.return_to_hand(card):
		for i in left_top_draw:
			context.draw_mana()


func frees_after_extra_draw() -> bool:
	return free_after_extra_draw


func frees_when_top_at_turn_start() -> bool:
	return free_at_top_on_turn_start


## 詳細の文（カード使用の画面）。カード面の文に、立てているキーワードの定義（SPEC のキーワード定義）を添える。
func detail_text() -> String:
	var notes := PackedStringArray()
	if counter:
		notes.append("反撃＝得たバリア分の反撃値を得て、バリアで受けたダメージを返し反撃値が減る")
	if crush:
		notes.append("粉砕＝敵バリアを割り切ったら敵の袋マナ1個をランダム破壊")
	if piercing:
		notes.append("貫通＝バリア無視")
	if absorb:
		notes.append("吸収＝敵HPへの与ダメージ半分（切り捨て）を回復")
	if damage_equals_barrier_gained:
		notes.append("結界刺撃＝このカードで得たバリアの数値分ダメージ")
	if chain_draw:
		notes.append("結界連鎖＝このカードの使用でバリアを消費したら追加抽選1")
	match substitute:
		SubstitutePayment.BARRIER:
			notes.append("結界代償＝マナの代わりにバリア2で1マナ分を払える")
		SubstitutePayment.LIFE:
			notes.append("ライフ代替＝1マナを2ライフで払える")
	if cost_reduction_hp > 0:
		notes.append("HP%d以下でコスト−%d（右側の枠から減る）" % [cost_reduction_hp, cost_reduction_slots])
	if swap_ends:
		notes.append("入替＝デッキ最上と最下の入替")
	if reorder_top > 0:
		notes.append("整列＝デッキ上%d枚の並べ替え（順番を選べる）" % reorder_top)
	if send_to_bottom:
		notes.append("底送り＝使用済み1枚をデッキ底へ送る（選べる）")
	if swap_ends or reorder_top > 0 or send_to_bottom or replay or shifted_barrier > 0 or shifted_draw > 0 or damage_per_shifted_card > 0:
		notes.append("転位＝効果によってデッキ内の位置が変わること、またはデッキに入ること（手札への移動は含めない）")
	if condition == Condition.USED_TWO_COLORS or condition == Condition.USED_THREE_COLORS:
		notes.append("使用済みの色＝固定色は常に数え、任意・変色の枠は払った色を数える。踏み倒しと白マナ払いは数えない。自分の色は数えない")
	return text if notes.is_empty() else "%s\n%s" % [text, "\n".join(notes)]


func exhausts_on_use() -> bool:
	return exhausts


func substitute_payment() -> int:
	return substitute


func cost_for(base: Array[int], user: Combatant) -> Array[int]:
	if cost_reduction_hp <= 0 or user.hp > cost_reduction_hp:
		return base
	var reduced: Array[int] = []
	reduced.assign(base.slice(0, maxi(base.size() - cost_reduction_slots, 0)))
	return reduced


## 条件を満たしているか（この使用の前の、この自ターンの履歴で判定する）。
func _condition_met(user: Combatant) -> bool:
	var record: TurnRecord = user.turn_record
	match condition:
		Condition.HP_LOST:
			return record.hp_lost > 0
		Condition.BARRIER_BROKEN:
			return record.enemy_barrier_broken
		Condition.BARRIER_GAINED:
			return record.barrier_gained > 0
		Condition.USED_TWO_COLORS:
			return user.column != null and user.column.used_colors().size() >= 2
		Condition.USED_THREE_COLORS:
			return user.column != null and user.column.used_colors().size() >= 3
		Condition.OTHER_CARD_HIT_HP:
			# 履歴の最後は今の使用なので除く。
			var plays: Array[PlayRecord] = record.plays
			for i in plays.size() - 1:
				for result in plays[i].body_damage:
					if result.hp_damage > 0:
						return true
			return false
	return false


## 半分（切り捨て）。
static func _half(value: int) -> int:
	@warning_ignore("integer_division")
	return value / 2
