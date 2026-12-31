class_name SimCardEffect
extends CardEffect
## 3流派プール検証（M4-SIM-002）のカード効果。シミュレーション専用で、本編のカードには使わない。
## 数値・条件・キーワードをパラメータで持ち、1つの解決の流れで順に処理する：
## 使用前の条件の判定 → 自傷 → バリア消費 → バリア獲得（倍化）→ 反撃値 → ダメージ（吸収・粉砕）→ 回復 → 追加抽選 → 結界連鎖 → 爆弾化。
## 強化は本節の対象外なので、強化済みかは見ない。
## カード面の文は SPEC の効果の表の文をそのまま持つ（数値をパラメータからは作らない）。キーワードの説明は、立てているキーワードから詳細の文（detail_text）に添える。
## 第2段階で実装する列操作系などは implemented を false にし、画面で判別できるようにする。
## 未実装のカードは、既存の仕組みで賄える数値部分（ダメージ・バリアなど）だけを解決し、列操作などの未実装部分は何もしない。

## ダメージを増やす条件。
enum Condition { NONE, HP_LOST, OTHER_CARD_HIT_HP, BARRIER_BROKEN, BARRIER_GAINED }

## カード面の短い文（SPEC の効果の表の文）。
var text: String = ""
## 実装済みか。false なら第2段階の未実装で、未実装の部分は何もしない。
var implemented: bool = true
## 未実装の部分の説明（第2段階で実装する内容。実装済みなら空）。
var missing: String = ""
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


## パラメータを辞書で渡して作る（キーはこのクラスの変数名）。存在しない変数名・型の違いは push_error して null。
static func create(p_text: String, params: Dictionary = {}) -> SimCardEffect:
	var effect := SimCardEffect.new()
	effect.text = p_text
	for key: String in params:
		if not (key in effect):
			push_error("SimCardEffect に %s という項目はありません。" % key)
			return null
		effect.set(key, params[key])
	if effect.implemented == (effect.missing != ""):
		push_error("implemented と missing が食い違っています：%s" % p_text)
		return null
	return effect


func find_error(usage: Usage) -> String:
	if usage.choice != null:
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


## 詳細の文（カード使用の画面）。カード面の文に、立てているキーワードの定義（SPEC のキーワード定義）を添える。
## 未実装のカードは、未実装の部分と、数値部分だけ解決することを添える。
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
	if not implemented:
		notes.append("未実装の部分：%s。実装済みの数値部分だけ解決する" % missing)
	var result: String = text if implemented else "【未実装】%s" % text
	return result if notes.is_empty() else "%s\n%s" % [result, "\n".join(notes)]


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
