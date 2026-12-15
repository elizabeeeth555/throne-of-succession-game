class_name ReflectiveArmorTrait
extends CombatantTrait
## 黒玻璃の近衛の特性「反照の鎧」：各英雄自ターン最初の攻撃カードの全直接ダメージを無効化し、無効化した合計の半分（切り上げ・上限6）を
## 反照として、次の敵ターンの最初の攻撃に反照×3を一度加算する。攻撃しなければ失効。
## 特性は状態を持たないので、戦闘開始時に鎧の待機効果（ReflectiveArmorPending）を付け、反照の合計は待機効果（ReflectionPending）が持つ。


func on_battle_start(context: TraitContext) -> void:
	context.add_pending_effect(ReflectiveArmorPending.new())


## 今の反照（次の敵ターンの最初の攻撃への加算の元）。付いていなければ0。表示用。
func reflection_of(owner: Combatant) -> int:
	var effect: PendingEffect = owner.find_pending_effect(PendingEffectKeys.REFLECTION)
	return (effect as ReflectionPending).reflection() if effect != null else 0
