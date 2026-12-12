class_name BranchOutcome
extends RefCounted
## 分岐術の枝1つの効果。指定しない値は0。

## 相手に与える直接・通常のダメージ（通常, 強化後）。
var damage: Upgradable
## 自分が得るバリア（通常, 強化後）。
var barrier: Upgradable
## 即時に追加で引く個数（強化で変わらない）。
var extra_draw: int


## 負の値があれば push_error して null を返す。
static func create(p_damage: Upgradable = null, p_barrier: Upgradable = null, p_extra_draw: int = 0) -> BranchOutcome:
	var outcome := BranchOutcome.new()
	outcome.damage = p_damage if p_damage != null else Upgradable.new(0, 0)
	outcome.barrier = p_barrier if p_barrier != null else Upgradable.new(0, 0)
	outcome.extra_draw = p_extra_draw
	if outcome.damage.normal < 0 or outcome.damage.upgraded < 0 or outcome.barrier.normal < 0 or outcome.barrier.upgraded < 0 or p_extra_draw < 0:
		push_error("負の値は指定できません。")
		return null
	return outcome
