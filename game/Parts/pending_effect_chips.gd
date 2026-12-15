class_name PendingEffectChips
extends HFlowContainer
## 待機効果のアイコン（小さなチップ）の並び。HPバーの下に置く（M4-UI-001）。
## 1つの効果につき1チップ（PendingEffectChip）で、効果のキーで既存のチップを使い回す。幅に収まらないときは折り返す。効果がなければ空（見えない）。

var _chips: Dictionary = {}


func show_effects(effects: Array[PendingEffect]) -> void:
	var raw: Array[String] = []
	for effect in effects:
		raw.append(effect.key())

	var ids := PartSync.unique_ids(raw)
	PartSync.sync(self, _chips, ids, func(_id: String) -> Node: return PendingEffectChip.create())
	for i in effects.size():
		(_chips[ids[i]] as PendingEffectChip).show_effect(effects[i])
