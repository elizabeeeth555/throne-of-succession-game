class_name BellRitualTrait
extends CombatantTrait
## 灰鐘の司祭の特性「砕鐘の儀」：戦闘開始時および各敵自ターン開始時にバリア20へ再設定し、英雄が10削るごとに蓄力−1・司祭のHPに8ダメージ。
## 特性は状態を持たないので、戦闘開始時に最初のバリアと状態の待機効果（BellRitualPending）を付ける。


func on_battle_start(context: TraitContext) -> void:
	context.set_barrier(BellRitualPending.BARRIER)
	context.add_pending_effect(BellRitualPending.new())


## 表示用：蓄力と、今のバリア付与で削られたバリアの累計。状態がなければ null。
func state_of(owner: Combatant) -> Variant:
	var effect: PendingEffect = owner.find_pending_effect(PendingEffectKeys.BELL_RITUAL)
	return effect as BellRitualPending
