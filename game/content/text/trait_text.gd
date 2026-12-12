class_name TraitText
extends RefCounted
## 陣営の特性の表示用の文。数値は特性のパラメータから作る。


## 特性の名前。名前を作れない特性なら push_error して空文字。
static func name_of(trait_instance: CombatantTrait) -> String:
	if trait_instance is RoyalCommandTrait:
		return "王の号令"
	push_error("この特性の名前は作れません。")
	return ""


## 特性の効果の短い文。文を作れない特性なら push_error して空文字。
static func describe(trait_instance: CombatantTrait) -> String:
	if trait_instance is RoyalCommandTrait:
		return "防御カードの後、最初の攻撃カードでバリア%d（1ターン1回）" % (trait_instance as RoyalCommandTrait).barrier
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
	return null
