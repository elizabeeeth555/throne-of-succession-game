class_name EnemyDefinition
extends RefCounted
## 敵1種類の定義。戦闘での条件（HP・使えるもの・袋・抽選数・プール上限）と、行動の選び方を持つ。

## 表示名とは別の不変のID。固有行動のIDの前半と同じにする。
var id: String
## 表示・記録用の名前。
var name: String
## 戦闘開始時の条件。値の検証は戦闘の開始時（Battle.start）に行う。
var setup: CombatantSetup
var strategy: EnemyStrategy


## IDの指定がない、名前が空、条件・行動の選び方がない、または固有行動のIDの前半が敵のIDと違う場合は、push_error して null を返す。
static func create(p_id: String, p_name: String, p_setup: CombatantSetup, p_strategy: EnemyStrategy) -> EnemyDefinition:
	if not EnemyId.is_valid(p_id):
		push_error("敵のIDが指定されていないか、書式が正しくありません：%s" % p_id)
		return null
	if p_name.strip_edges().is_empty():
		push_error("敵の名前が空です。")
		return null
	if p_setup == null or p_strategy == null:
		push_error("戦闘の条件と行動の選び方が必要です。")
		return null
	for playable in p_setup.playables:
		if playable is EnemyAction and not EnemyActionId.belongs_to((playable as EnemyAction).id, p_id):
			push_error("固有行動 %s のIDの前半が敵のID %s と違います。" % [playable.key, p_id])
			return null
	var definition := EnemyDefinition.new()
	definition.id = p_id
	definition.name = p_name
	definition.setup = p_setup
	definition.strategy = p_strategy
	return definition
