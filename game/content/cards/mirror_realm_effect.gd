class_name MirrorRealmEffect
extends CardEffect
## 鏡界（レア）：即時効果を持たず、直後の敵ターンの最初の直接攻撃を完全に無効にして、その量を保存する待機効果（MirrorRealmPending）だけを付ける。
## 保存した量は次の自ターンの最初の攻撃カードのダメージに加算する。保存の上限は通常15、強化後は撤廃。

## 保存の上限（通常, 強化後）。負は上限なし。
var cap: Upgradable


## 値が指定されていなければ push_error して null を返す。
static func create(p_cap: Upgradable) -> MirrorRealmEffect:
	if p_cap == null:
		push_error("保存の上限が指定されていません。")
		return null
	var effect := MirrorRealmEffect.new()
	effect.cap = p_cap
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	context.add_pending_effect(MirrorRealmPending.new(cap.get_value(usage.used.is_upgraded)))


func declares_pending_effect() -> bool:
	return true


func pending_effect_key() -> String:
	return PendingEffectKeys.MIRROR_REALM


func has_immediate_effect() -> bool:
	return false
