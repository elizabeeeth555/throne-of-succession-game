class_name NextCardBonusEffect
extends CardEffect
## 次のカードへの加算だけを付けるカードの共通効果：即時効果を持たず、次のカードの正のダメージ・バリアに加算する待機効果
## （NextCardBonusPending）だけを付ける。同名の待機効果が残っている間は使えない。
## 派生（基本補助など）が、待機効果のキー（pending_effect_key）と付ける待機効果（_create_pending）だけを変えて使う。

## 次のカードの正のダメージ・バリアに足す量（通常, 強化後）。
var bonus: Upgradable


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	context.add_pending_effect(_create_pending(bonus.get_value(usage.used.is_upgraded)))


func declares_pending_effect() -> bool:
	return true


func has_immediate_effect() -> bool:
	return false


## 付ける待機効果を作る。bonus は使ったカードが強化済みかで決まった値。
func _create_pending(_value: int) -> NextCardBonusPending:
	return null


## 加算量が負でなければ true。
static func is_valid_bonus(value: Upgradable) -> bool:
	return value != null and value.normal >= 0 and value.upgraded >= 0
