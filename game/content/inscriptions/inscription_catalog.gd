class_name InscriptionCatalog
extends RefCounted
## 刻印の条件11種・効果10種（M4-INS-001。初回試遊値）と、初期刻印の専用弱効果3種の定義。
## ランが持つ刻印（Inscription＝IDと色だけ）から、戦闘で働く刻印（CombatInscription）を作る。

# 条件のID（表示名とは別の不変の値）。
const MODULATION: String = "modulation"
const ATTACK_DEFENSE: String = "attack_defense"
const GROUNDWORK: String = "groundwork"
const ATTUNEMENT: String = HeroLoadout.ATTUNEMENT
const ENSEMBLE: String = "ensemble"
const EXHAUST: String = "exhaust"
const CHAIN_SLASH: String = "chain_slash"
const TRICOLOR: String = "tricolor"
const FULL_POWER: String = "full_power"
const CHARGE: String = "charge"
const IRON_WALL: String = "iron_wall"

# 効果のID。
const PURSUIT: String = "pursuit"
const PROTECTION: String = "protection"
const EMPOWER: String = "empower"
const SHATTER: String = "shatter"
const RECOLOR: String = "recolor"
const PIERCE: String = "pierce"
const RESTRAIN: String = "restrain"
const REFLUX: String = "reflux"
const EXTRACT: String = "extract"
const SMASH: String = "smash"

## 同調（色を指定する条件）。
const COLOR_CONDITIONS: Array[String] = [ATTUNEMENT]

static var _workshop_pool: InscriptionPool = null


## 条件のID（低・中・高の順）。
static func condition_ids() -> Array[String]:
	return [MODULATION, ATTACK_DEFENSE, GROUNDWORK, ATTUNEMENT, ENSEMBLE, EXHAUST, CHAIN_SLASH, TRICOLOR, FULL_POWER, CHARGE, IRON_WALL]


## 効果のID（基本・戦術・強力の順。初期刻印の専用弱効果は含まない）。
static func effect_ids() -> Array[String]:
	return [PURSUIT, PROTECTION, EMPOWER, SHATTER, RECOLOR, PIERCE, RESTRAIN, REFLUX, EXTRACT, SMASH]


## 刻印工房（M4-INS-002）の母集団：条件は難度（低・中・高）、効果は区分（基本・戦術・強力）の順。
static func workshop_pool() -> InscriptionPool:
	if _workshop_pool == null:
		_workshop_pool = InscriptionPool.create(
			[[MODULATION, ATTACK_DEFENSE, GROUNDWORK], [ATTUNEMENT, ENSEMBLE, EXHAUST, CHAIN_SLASH], [TRICOLOR, FULL_POWER, CHARGE, IRON_WALL]],
			[[PURSUIT, PROTECTION, EMPOWER, SHATTER], [RECOLOR, PIERCE, RESTRAIN], [REFLUX, EXTRACT, SMASH]],
			COLOR_CONDITIONS)
	return _workshop_pool


## ランの刻印が、戦闘で働く定義を持つか。
static func is_known(inscription: Inscription) -> bool:
	return inscription != null and _condition(inscription.condition, inscription.condition_color) != null and _effect(inscription.effect) != null


## ランの刻印から、戦闘で働く刻印を作る。条件・効果を知らない（同調に色がないなど）なら push_error して null。
static func build(inscription: Inscription) -> CombatInscription:
	if inscription == null:
		push_error("刻印が指定されていません。")
		return null
	var condition: InscriptionCondition = _condition(inscription.condition, inscription.condition_color)
	var effect: InscriptionEffect = _effect(inscription.effect)
	if condition == null or effect == null:
		push_error("刻印の条件または効果を知りません：%s／%s" % [inscription.condition, inscription.effect])
		return null
	return CombatInscription.create(condition, effect, inscription)


static func _condition(id: String, color: Variant) -> InscriptionCondition:
	match id:
		MODULATION:
			return ModulationCondition.new()
		ATTACK_DEFENSE:
			return AttackDefenseCondition.new()
		GROUNDWORK:
			return PaymentCountCondition.create(PaymentCountCondition.Source.POOL, 1)
		ATTUNEMENT:
			if color is int and ManaColor.is_defined(color):
				return AttunementCondition.create(color)
			return null
		ENSEMBLE:
			return EnsembleCondition.new()
		EXHAUST:
			return PaymentCountCondition.create(PaymentCountCondition.Source.DRAWN, 3)
		CHAIN_SLASH:
			return ChainSlashCondition.new()
		TRICOLOR:
			return TricolorCondition.new()
		FULL_POWER:
			return PaymentCountCondition.create(PaymentCountCondition.Source.ANY, 4)
		CHARGE:
			return PaymentCountCondition.create(PaymentCountCondition.Source.POOL, 2)
		IRON_WALL:
			return IronWallCondition.new()
	return null


static func _effect(id: String) -> InscriptionEffect:
	match id:
		PURSUIT:
			return DamageInscriptionEffect.create(3)
		PROTECTION:
			return BarrierInscriptionEffect.create(3)
		EMPOWER:
			return NextCardBonusInscriptionEffect.create(PendingEffectKeys.INSCRIPTION_EMPOWER, 3)
		SHATTER:
			return ShatterInscriptionEffect.new()
		RECOLOR:
			return RecolorInscriptionEffect.new()
		PIERCE:
			return PierceInscriptionEffect.new()
		RESTRAIN:
			return RestrainInscriptionEffect.new()
		REFLUX:
			return RefluxInscriptionEffect.new()
		EXTRACT:
			return ExtractInscriptionEffect.new()
		SMASH:
			return DamageInscriptionEffect.create(7)
		HeroLoadout.STARTER_DAMAGE:
			return DamageInscriptionEffect.create(1)
		HeroLoadout.STARTER_BARRIER:
			return BarrierInscriptionEffect.create(1)
		HeroLoadout.STARTER_NEXT_CARD_BONUS:
			return NextCardBonusInscriptionEffect.create(PendingEffectKeys.INSCRIPTION_STARTER_BONUS, 1)
	return null
