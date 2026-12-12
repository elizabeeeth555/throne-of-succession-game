class_name DamageResolver
extends RefCounted
## ダメージの計算と適用。勝敗の判定はしない（Battle が適用のたびに1か所で行う）。


## 受ける陣営の今のバリア・HPに対して、ダメージ1件の結果を計算する。状態は変えない。
## 計算の順番：基礎値 → 倍率 → 加算 → 無効化 → 吸収・貫通 → HP。
## modification は与える側の待機効果による修正（修正しないなら null）。
static func calculate(target: Combatant, base_amount: int, context: DamageContext, modification: OutgoingTotal = null) -> DamageResult:
	assert(base_amount >= 0, "基礎値が負です。")
	# 基礎値：カード固有の値は効果が確定して渡す。
	# 倍率（切り捨て）→ 加算：別名の効果は併用できる。
	var amount: int = modification.apply(base_amount) if modification != null else base_amount

	# 無効化：受けるダメージを無効にする効果を入れるときに、ここに置く。今は無効化しない。
	var nullified: int = 0
	amount -= nullified

	# 吸収・貫通：バリア無視なら全量、通常なら貫通量（無効化の後の量まで）をバリアに吸収させない。
	var passing: int = amount if context.mitigation == DamageMitigation.IGNORE_BARRIER else mini(context.piercing, amount)
	var barrier_damage: int = mini(target.barrier, amount - passing)

	# HP：吸収されなかった残り。HPを0未満にしない。
	var hp_damage: int = mini(target.hp, amount - barrier_damage)
	return DamageResult.new(barrier_damage, hp_damage, nullified)


## ダメージ1件を計算して受ける陣営に適用し、結果を返す。
static func apply(target: Combatant, base_amount: int, context: DamageContext, modification: OutgoingTotal = null) -> DamageResult:
	var result: DamageResult = calculate(target, base_amount, context, modification)
	target.apply_damage(result)
	return result
