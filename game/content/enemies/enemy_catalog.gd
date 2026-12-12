class_name EnemyCatalog
extends RefCounted
## ゲームで使う敵の定義の一覧。

# 固有行動は強化しないので、数値だけの効果（FixedEffect）の通常と強化後には同じ値を入れる。
static var _sentry_strike: EnemyAction = EnemyAction.create("soot_blade_sentry.strike", CardKind.ATTACK, [CostSlot.RED], FixedEffect.create(Upgradable.new(6, 6), null))
static var _sentry_guard: EnemyAction = EnemyAction.create("soot_blade_sentry.guard", CardKind.DEFENSE, [CostSlot.BLUE], FixedEffect.create(null, Upgradable.new(3, 3)))

## 煤刃の衛兵。HP23・袋は赤2青2・抽選1／プール0・赤1：6ダメージ、青1：バリア3。
static var soot_blade_sentry: EnemyDefinition = EnemyDefinition.create(
	"soot_blade_sentry",
	"煤刃の衛兵",
	CombatantSetup.new(
		23,
		[_sentry_strike, _sentry_guard] as Array[Playable],
		[ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.BLUE] as Array[int],
		1,
		0,
		[] as Array[CombatantTrait],
		true),
	SootBladeSentryStrategy.new())

## 初代王（王戦の敵）。HP48・袋は赤3青3黄3・抽選3／プール2。手札は斬撃・重撃・結界・基本防御・増幅（通常版）の5枚で、
## 刻印・カード強化はない。特性「王の号令」（防御カードの後の最初の攻撃カードでバリア2）を持ち、行動は汎用ボスAI（BossStrategy）で選ぶ。
static var first_king: EnemyDefinition = EnemyDefinition.create(
	"first_king",
	"初代王",
	CombatantSetup.new(
		48,
		_king_hand([CardCatalog.slash, CardCatalog.heavy_blow, CardCatalog.ward, CardCatalog.basic_defense, CardCatalog.amplify]),
		[
			ManaColor.RED, ManaColor.RED, ManaColor.RED,
			ManaColor.BLUE, ManaColor.BLUE, ManaColor.BLUE,
			ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.YELLOW,
		] as Array[int],
		3,
		2,
		[RoyalCommandTrait.create(2)] as Array[CombatantTrait],
		true),
	BossStrategy.new())

static var _all: Array[EnemyDefinition] = []


## 戦闘での定義があるすべての敵（読み取り専用）。
static func all() -> Array[EnemyDefinition]:
	if _all.is_empty():
		var definitions: Array[EnemyDefinition] = [soot_blade_sentry, first_king]
		definitions.make_read_only()
		_all = definitions
	return _all


## IDから戦闘での定義を引く。まだ定義のない敵は null（エラーにはしない）。
static func find(id: String) -> EnemyDefinition:
	for definition in all():
		if definition.id == id:
			return definition
	return null


## マップの戦闘で実際に戦う敵の定義。戦闘での定義がまだない敵（EnemyRoster にIDと名前だけある敵）は、
## 初戦固定の敵（煤刃の衛兵）の定義で代えて戦う。
static func for_battle(id: String) -> EnemyForBattle:
	var definition: EnemyDefinition = find(id)
	if definition != null:
		return EnemyForBattle.new(definition, false)
	return EnemyForBattle.new(soot_blade_sentry, true)


## 王の手札。強化しない個体を、並べた順に個体ID 1 から作る（個体IDは陣営の中で一意であればよい）。
static func _king_hand(cards: Array[CardDefinition]) -> Array[Playable]:
	var hand: Array[Playable] = []
	for i in cards.size():
		hand.append(CardInstance.new(i + 1, cards[i], false))
	return hand
