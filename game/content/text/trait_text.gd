class_name TraitText
extends RefCounted
## 陣営の特性の表示用の文。数値は特性のパラメータから作る。


## 特性の名前。名前を作れない特性なら push_error して空文字。
static func name_of(trait_instance: CombatantTrait) -> String:
	if trait_instance is RoyalCommandTrait:
		return "王の号令"
	if trait_instance is ReflectiveArmorTrait:
		return "反照の鎧"
	if trait_instance is BellRitualTrait:
		return "砕鐘の儀"
	push_error("この特性の名前は作れません。")
	return ""


## 特性の効果の短い文。文を作れない特性なら push_error して空文字。
static func describe(trait_instance: CombatantTrait) -> String:
	if trait_instance is RoyalCommandTrait:
		return "防御カードの後、最初の攻撃カードでバリア%d（1ターン1回）" % (trait_instance as RoyalCommandTrait).barrier
	if trait_instance is ReflectiveArmorTrait:
		return "英雄の最初の攻撃カードを無効化。無効にした量の半分（切り上げ・上限%d）×%dを、次の敵ターン最初の攻撃に加算" % [ReflectionPending.REFLECTION_CAP, ReflectionPending.MULTIPLIER]
	if trait_instance is BellRitualTrait:
		return "自ターン開始時にバリア%dへ再設定。バリアを%d削られるごとに蓄力−1・自身のHPに%dダメージ" % [BellRitualPending.BARRIER, BellRitualPending.STEP, BellRitualPending.HP_DAMAGE]
	push_error("この特性の文は作れません。")
	return ""


## 特性の今の自ターンでの状態の短い文。状態を持たない特性は null。
static func state_of(trait_instance: CombatantTrait, owner: Combatant) -> Variant:
	if trait_instance is RoyalCommandTrait:
		match (trait_instance as RoyalCommandTrait).state_of(owner):
			RoyalCommandState.WAITING:
				return "防御カード待ち"
			RoyalCommandState.READY:
				return "次の攻撃カードで発動"
			RoyalCommandState.TRIGGERED:
				return "このターンは発動済み"
	if trait_instance is ReflectiveArmorTrait:
		var reflection: int = (trait_instance as ReflectiveArmorTrait).reflection_of(owner)
		return "反照%d（次の最初の攻撃に+%d）" % [reflection, reflection * ReflectionPending.MULTIPLIER] if reflection > 0 else "反照なし"
	if trait_instance is BellRitualTrait:
		var bell: BellRitualPending = (trait_instance as BellRitualTrait).state_of(owner)
		if bell != null:
			return "蓄力%d／%d　削られたバリア%d／%d" % [bell.charge, BellRitualPending.MAX_CHARGE, bell.shattered, BellRitualPending.BARRIER]
	return null


## 敵の自ターンでなくても状態を出す特性か（英雄の自ターンの間に状態が変わる特性）。
static func shows_state_outside_owner_turn(trait_instance: CombatantTrait) -> bool:
	return trait_instance is ReflectiveArmorTrait or trait_instance is BellRitualTrait
