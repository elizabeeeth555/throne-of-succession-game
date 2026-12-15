class_name BellRitualPending
extends PendingEffect
## 灰鐘の司祭の特性「砕鐘の儀」の状態：蓄力と、今のバリア付与（バリア20への再設定）で英雄が削ったバリアの累計。戦闘の間ずっと付いている。
## ・自ターン開始時にバリアを BARRIER へ再設定し、累計を0に戻す（蓄力は持ち越す）。
## ・英雄が削ったバリアの累計が STEP を超えるごとに、蓄力−1（最低0）と司祭のHPに HP_DAMAGE のダメージ。各閾値は同じ付与につき1回。
##   削った量は実際にバリアが減った量だけを数える（自然失効・再設定・HPへの貫通のみの減少は数えない）。
## ・司祭の固有行動：鳴鐘（BellChimeEffect）で蓄力+1（上限 MAX_CHARGE）、撃鐘（BellStrikeEffect）の解決後に蓄力0。
## 持ち主の状態は変えずに付け替えて更新する（待機効果は付けた後に書き換えない）。

const BARRIER: int = 20
const STEP: int = 10
const HP_DAMAGE: int = 8
const MAX_CHARGE: int = 3

## 蓄力。
var charge: int
## 今のバリア付与で英雄が削ったバリアの累計。
var shattered: int


func _init(p_charge: int = 0, p_shattered: int = 0) -> void:
	charge = p_charge
	shattered = p_shattered


## 持ち主の今の蓄力。状態がなければ0。
static func charge_of(owner: Combatant) -> int:
	var effect: PendingEffect = owner.find_pending_effect(PendingEffectKeys.BELL_RITUAL)
	return (effect as BellRitualPending).charge if effect != null else 0


func key() -> String:
	return PendingEffectKeys.BELL_RITUAL


func expiry() -> int:
	return PendingEffectExpiry.NEVER


func on_owner_turn_started(effect_context: PendingEffectContext) -> void:
	effect_context.set_barrier(BARRIER)
	effect_context.replace(BellRitualPending.new(charge, 0))


func on_damage_taken(context: DamageContext, result: DamageResult, effect_context: PendingEffectContext) -> void:
	if context.source == effect_context.actor or result.barrier_damage <= 0:
		return
	var total: int = mini(BARRIER, shattered + result.barrier_damage)
	var crossed: int = total / STEP - shattered / STEP
	# 蓄力の減少とHPダメージは同じ解決の単位で処理する（先に状態を更新してから自傷を適用する）。
	effect_context.replace(BellRitualPending.new(maxi(0, charge - crossed), total))
	if crossed > 0:
		effect_context.lose_hp(HP_DAMAGE * crossed)


func on_play_resolved(usage: Usage, effect_context: PendingEffectContext) -> void:
	if usage.used.effect is BellChimeEffect:
		effect_context.replace(BellRitualPending.new(mini(MAX_CHARGE, charge + 1), shattered))
	elif usage.used.effect is BellStrikeEffect:
		effect_context.replace(BellRitualPending.new(0, shattered))
