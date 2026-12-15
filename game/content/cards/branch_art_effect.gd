class_name BranchArtEffect
extends CardEffect
## 分岐術：任意枠（2枠目）に実際に払った色で枝を選ぶ。赤・青・黄の枝をそれぞれ持つ。
## 追加の抽選は当ターン抽選と同じ扱い（使え、保存もできる）。白で払った場合は、指定した色の枝。

# 印字コスト「黄＋任意」の任意枠。分岐は印字ではなく実際に払った色で判定する。
const _BRANCH_SLOT_INDEX: int = 1

## 任意枠を赤で払った場合。
var red: BranchOutcome
## 任意枠を青で払った場合。
var blue: BranchOutcome
## 任意枠を黄で払った場合。
var yellow: BranchOutcome


## 枝のどれかが null なら push_error して null を返す（枝の値の検証は BranchOutcome.create が行う）。
static func create(p_red: BranchOutcome, p_blue: BranchOutcome, p_yellow: BranchOutcome) -> BranchArtEffect:
	if p_red == null or p_blue == null or p_yellow == null:
		push_error("分岐の枝が指定されていません。")
		return null
	var effect := BranchArtEffect.new()
	effect.red = p_red
	effect.blue = p_blue
	effect.yellow = p_yellow
	return effect


func find_error(usage: Usage) -> String:
	if usage.choice != null:
		return "選択を受け付けません。"
	return "" if usage.paid.size() > _BRANCH_SLOT_INDEX else "分岐を決める枠の支払いがありません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	# 分岐は実際に払った色で決める（白で払った場合は、指定した色の枝）。
	var color: int = usage.paid_colors[_BRANCH_SLOT_INDEX]
	var outcome: BranchOutcome = outcome_of(color)
	if outcome == null:
		push_error("%s の枝はありません。" % ManaColor.to_name(color))
		return

	# 0の値は適用しない（与えていないダメージ・バリアを履歴や通知に残さない）。
	var upgraded: bool = usage.used.is_upgraded
	var damage_value: int = outcome.damage.get_value(upgraded)
	if damage_value > 0:
		context.deal_damage(damage_value, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
	var barrier_value: int = outcome.barrier.get_value(upgraded)
	if barrier_value > 0:
		context.gain_barrier(barrier_value)
	for i in outcome.extra_draw:
		context.draw_mana()


## 任意枠に払った色の枝。枝のない色なら null。
func outcome_of(color: int) -> BranchOutcome:
	match color:
		ManaColor.RED:
			return red
		ManaColor.BLUE:
			return blue
		ManaColor.YELLOW:
			return yellow
	return null
