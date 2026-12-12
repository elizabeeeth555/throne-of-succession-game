class_name PlayableText
extends RefCounted
## カード・固有行動の表示用の短い文。文は手書きせず効果のパラメータから作るので、数値を直せば表示もそろう。

const _SLOT_NAMES: Dictionary = {
	CostSlot.RED: "赤",
	CostSlot.BLUE: "青",
	CostSlot.YELLOW: "黄",
	CostSlot.ANY: "任意",
}


## 表示名。カードはカードの名前（強化済みなら記号付き）。固有行動は名前を持たないので「赤1：6ダメージ」の形。
## 文を作れない使えるものなら push_error して空文字。
static func name_of(playable: Playable) -> String:
	if playable is CardInstance:
		return (playable as CardInstance).name
	if playable is EnemyAction:
		var text: String = describe(playable)
		return "" if text == "" else "%s：%s" % [cost_text(playable.cost), text]
	push_error("この使えるものの表示名は作れません。")
	return ""


## 効果の短い文（強化済みなら強化後の数値）。文を作れない効果なら push_error して空文字。
static func describe(playable: Playable) -> String:
	var upgraded: bool = playable.is_upgraded
	var effect: CardEffect = playable.effect
	if effect is FixedEffect:
		var fixed := effect as FixedEffect
		return _values(fixed.damage.get_value(upgraded), fixed.barrier.get_value(upgraded), 0)
	if effect is NextCardBonusEffect:
		return "次のカードのダメージ・バリア+%d" % (effect as NextCardBonusEffect).bonus.get_value(upgraded)
	if effect is AmplifyEffect:
		return "次のダメージを%s倍（切り捨て）。次の自ターン終了まで" % _multiplier((effect as AmplifyEffect).multiplier_percent.get_value(upgraded))
	if effect is ParryEffect:
		return "バリア%d。次の敵ターンに直接攻撃を吸収したら、次の自ターンに1個追加で引く" % (effect as ParryEffect).barrier.get_value(upgraded)
	if effect is BranchArtEffect:
		var branch := effect as BranchArtEffect
		return "任意枠が赤：%s／青：%s／黄：%s" % [_branch(branch.red, upgraded), _branch(branch.blue, upgraded), _branch(branch.yellow, upgraded)]
	push_error("この効果の文は作れません。")
	return ""


## 印字コストの文。すべて同じ色なら「赤2」、混ざっていれば印字の順に「黄＋任意」。
static func cost_text(cost: Array[int]) -> String:
	if cost.is_empty():
		return "なし"
	var distinct: Dictionary = {}
	for slot in cost:
		distinct[slot] = true
	if distinct.size() == 1:
		return "%s%d" % [_SLOT_NAMES[cost[0]], cost.size()]
	var names: PackedStringArray = []
	for slot in cost:
		names.append(_SLOT_NAMES[slot])
	return "＋".join(names)


## 百分率の倍率を「1.5」の形にする（小数は最大2桁、末尾の0は書かない）。
static func _multiplier(percent: int) -> String:
	var whole: int = percent / 100
	var fraction: int = percent % 100
	if fraction == 0:
		return str(whole)
	var digits: String = "%02d" % fraction
	if digits.ends_with("0"):
		digits = digits.substr(0, 1)
	return "%d.%s" % [whole, digits]


static func _branch(outcome: BranchOutcome, upgraded: bool) -> String:
	return _values(outcome.damage.get_value(upgraded), outcome.barrier.get_value(upgraded), outcome.extra_draw)


## 0の値は書かない（効果も0の値は適用しない）。
static func _values(damage: int, barrier: int, extra_draw: int) -> String:
	var parts: PackedStringArray = []
	if damage > 0:
		parts.append("%dダメージ" % damage)
	if barrier > 0:
		parts.append("バリア%d" % barrier)
	if extra_draw > 0:
		parts.append("%d個引く" % extra_draw)
	return "＋".join(parts)
