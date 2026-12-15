class_name CombatInscription
extends RefCounted
## 戦闘で働く刻印1つ：1つの条件×1つの効果。陣営の条件（CombatantSetup.inscription）として渡す。
## 各自ターン最大1回、カード・固有行動の解決の最後の段（ResolutionStage.INSCRIPTIONS）で判定する。刻印の効果で再び判定はしない。

var condition: InscriptionCondition
var effect: InscriptionEffect
## 表示・記録用の元データ（ランの刻印）。戦闘の解決には使わず、呼び出し側が文を作るのに使う。
var source: RefCounted


## 引数が不正なら push_error して null を返す。
static func create(p_condition: InscriptionCondition, p_effect: InscriptionEffect, p_source: RefCounted = null) -> CombatInscription:
	if p_condition == null or p_effect == null:
		push_error("刻印の条件と効果が必要です。")
		return null
	var inscription := CombatInscription.new()
	inscription.condition = p_condition
	inscription.effect = p_effect
	inscription.source = p_source
	return inscription
