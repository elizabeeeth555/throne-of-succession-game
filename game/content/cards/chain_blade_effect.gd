class_name ChainBladeEffect
extends CardEffect
## 連刃：直接ダメージを与える。この自ターンに、別のカードの直接ダメージが敵のHPまたはバリアを減らしていれば、増えた値のダメージを与える。
## 別のカードの本体の直接ダメージだけを見る（待機効果の反撃・追加ダメージ・強化マナ・刻印は見ない）。

## 通常のダメージ（通常, 強化後）。
var damage: Upgradable
## 別のカードが敵を削っていた場合のダメージ（通常, 強化後）。
var boosted_damage: Upgradable


## 負の値があれば push_error して null を返す。
static func create(p_damage: Upgradable, p_boosted_damage: Upgradable) -> ChainBladeEffect:
	if p_damage.normal < 0 or p_damage.upgraded < 0 or p_boosted_damage.normal < 0 or p_boosted_damage.upgraded < 0:
		push_error("負の値は指定できません。")
		return null
	var effect := ChainBladeEffect.new()
	effect.damage = p_damage
	effect.boosted_damage = p_boosted_damage
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func resolve(usage: Usage, context: EffectContext) -> void:
	var upgraded: bool = usage.used.is_upgraded
	var value: int = boosted_damage.get_value(upgraded) if _other_card_reduced_the_enemy(usage) else damage.get_value(upgraded)
	context.deal_damage(value, DamageOrigin.DIRECT, DamageMitigation.NORMAL)


# 履歴の最後は今の使用なので除く。
static func _other_card_reduced_the_enemy(usage: Usage) -> bool:
	var plays: Array[PlayRecord] = usage.user.turn_record.plays
	for i in plays.size() - 1:
		for result in plays[i].body_damage:
			if result.barrier_damage + result.hp_damage > 0:
				return true
	return false
