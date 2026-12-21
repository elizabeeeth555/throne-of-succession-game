class_name EnemyCatalog
extends RefCounted
## ゲームで使う敵の定義の一覧。

# 固有行動は強化しないので、数値だけの効果（FixedEffect）の通常と強化後には同じ値を入れる。
static var _sentry_strike: EnemyAction = EnemyAction.create("soot_blade_sentry.strike", CardKind.ATTACK, [CostSlot.RED], FixedEffect.create(Upgradable.new(6, 6), null))
static var _sentry_guard: EnemyAction = EnemyAction.create("soot_blade_sentry.guard", CardKind.DEFENSE, [CostSlot.BLUE], FixedEffect.create(null, Upgradable.new(3, 3)))

## 煤刃の衛兵。HP27・袋は赤2青2・抽選1／プール0・赤1：6ダメージ、青1：バリア3。
static var soot_blade_sentry: EnemyDefinition = EnemyDefinition.create(
	"soot_blade_sentry",
	"煤刃の衛兵",
	CombatantSetup.new(
		27,
		[_sentry_strike, _sentry_guard] as Array[Playable],
		[ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.BLUE] as Array[int],
		1,
		0,
		[] as Array[CombatantTrait],
		true),
	SootBladeSentryStrategy.new())

# 衛兵以外の通常敵の固有行動は、消費の大きい行動を先に並べる（PriorityActionStrategy は並び順で先の合法な行動を選ぶ）。
static func _action(id: String, kind: int, cost: Array[int], effect: CardEffect) -> EnemyAction:
	return EnemyAction.create(id, kind, cost, effect)


static func _fixed(damage: int, barrier: int) -> FixedEffect:
	return FixedEffect.create(Upgradable.new(damage, damage), Upgradable.new(barrier, barrier))


## 褪彩の呪術師。HP30・袋は赤1青1黄1・抽選1／プール1・赤1：7ダメージ、青1：バリア5、黄1：3ダメージ＋英雄プール1個破壊、赤黄：11ダメージ＋英雄プール1個破壊。
## 袋の抽選が1個なので、黄の1個だけを引いた自ターンは使わず保存し、次の赤と合わせて赤黄を使う機会を作る。
static var faded_hexer: EnemyDefinition = EnemyDefinition.create(
	"faded_hexer",
	"褪彩の呪術師",
	CombatantSetup.new(
		30,
		[
			_action("faded_hexer.hex_surge", CardKind.ATTACK, [CostSlot.RED, CostSlot.YELLOW], PoolBreakEffect.create(11)),
			_action("faded_hexer.strike", CardKind.ATTACK, [CostSlot.RED], _fixed(7, 0)),
			_action("faded_hexer.guard", CardKind.DEFENSE, [CostSlot.BLUE], _fixed(0, 5)),
			_action("faded_hexer.hex", CardKind.ATTACK, [CostSlot.YELLOW], PoolBreakEffect.create(3)),
		] as Array[Playable],
		[ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW] as Array[int],
		1,
		1,
		[] as Array[CombatantTrait],
		true),
	PriorityActionStrategy.new(ManaColor.YELLOW))

## 灰壁の守衛。HP34・袋は赤2青2・抽選2／プール0・赤2：10ダメージ、赤青：6ダメージ＋バリア2、青2：バリア6（単色の行動はない）。
static var ash_wall_warden: EnemyDefinition = EnemyDefinition.create(
	"ash_wall_warden",
	"灰壁の守衛",
	CombatantSetup.new(
		34,
		[
			_action("ash_wall_warden.smash", CardKind.ATTACK, [CostSlot.RED, CostSlot.RED], _fixed(10, 0)),
			_action("ash_wall_warden.brace", CardKind.ATTACK, [CostSlot.RED, CostSlot.BLUE], _fixed(6, 2)),
			_action("ash_wall_warden.wall", CardKind.DEFENSE, [CostSlot.BLUE, CostSlot.BLUE], _fixed(0, 6)),
		] as Array[Playable],
		[ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.BLUE] as Array[int],
		2,
		0,
		[] as Array[CombatantTrait],
		true),
	PriorityActionStrategy.new())

## 赤錆の処刑人。HP36・袋は赤3・抽選1／プール1・赤2：12ダメージ（単色の行動はない）。
## 抽選が1個なので、引いた赤を保存して次の自ターンの赤と合わせて使う。
static var rust_executioner: EnemyDefinition = EnemyDefinition.create(
	"rust_executioner",
	"赤錆の処刑人",
	CombatantSetup.new(
		36,
		[_action("rust_executioner.execute", CardKind.ATTACK, [CostSlot.RED, CostSlot.RED], _fixed(12, 0))] as Array[Playable],
		[ManaColor.RED, ManaColor.RED, ManaColor.RED] as Array[int],
		1,
		1,
		[] as Array[CombatantTrait],
		true),
	PriorityActionStrategy.new())

## 黒玻璃の近衛（エリート）。HP48・袋は赤2青2・抽選2／プール0・赤1：7ダメージ、青1：バリア3。特性「反照の鎧」。
static var black_glass_guard: EnemyDefinition = EnemyDefinition.create(
	"black_glass_guard",
	"黒玻璃の近衛",
	CombatantSetup.new(
		48,
		[
			_action("black_glass_guard.strike", CardKind.ATTACK, [CostSlot.RED], _fixed(7, 0)),
			_action("black_glass_guard.guard", CardKind.DEFENSE, [CostSlot.BLUE], _fixed(0, 3)),
		] as Array[Playable],
		[ManaColor.RED, ManaColor.RED, ManaColor.BLUE, ManaColor.BLUE] as Array[int],
		2,
		0,
		[ReflectiveArmorTrait.new()] as Array[CombatantTrait],
		true),
	PriorityActionStrategy.new())

## 灰鐘の司祭（エリート）。HP40・袋は黄2赤1・抽選1／プール0・蓄力上限3。黄1：4ダメージ＋蓄力1、赤1：6＋蓄力×12ダメージ（解決後に蓄力0）。
## 特性「砕鐘の儀」。袋の抽選が1個でプールがないので、引いた1個をそのターンに使う。
static var ash_bell_priest: EnemyDefinition = EnemyDefinition.create(
	"ash_bell_priest",
	"灰鐘の司祭",
	CombatantSetup.new(
		40,
		[
			_action("ash_bell_priest.toll", CardKind.ATTACK, [CostSlot.RED], BellStrikeEffect.create(6, 12)),
			_action("ash_bell_priest.chime", CardKind.ATTACK, [CostSlot.YELLOW], BellChimeEffect.create(4)),
		] as Array[Playable],
		[ManaColor.YELLOW, ManaColor.YELLOW, ManaColor.RED] as Array[int],
		1,
		0,
		[BellRitualTrait.new()] as Array[CombatantTrait],
		true),
	PriorityActionStrategy.new())

## 初代王（王戦の敵）。HP85・袋は赤3青3黄3・抽選3／プール2。手札は斬撃・重撃・結界・基本防御・増幅（通常版）の5枚で、
## 刻印・カード強化はない。特性「王の号令」（防御カードの後の最初の攻撃カードでバリア2）を持ち、行動は汎用ボスAI（BossStrategy）で選ぶ。
static var first_king: EnemyDefinition = EnemyDefinition.create(
	"first_king",
	"初代王",
	CombatantSetup.new(
		85,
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
		var definitions: Array[EnemyDefinition] = [soot_blade_sentry, faded_hexer, ash_wall_warden, rust_executioner, black_glass_guard, ash_bell_priest, first_king]
		definitions.make_read_only()
		_all = definitions
	return _all


## IDから戦闘での定義を引く。まだ定義のない敵は null（エラーにはしない）。
static func find(id: String) -> EnemyDefinition:
	for definition in all():
		if definition.id == id:
			return definition
	return null


## マップの戦闘で実際に戦う敵の定義。戦闘での定義がない敵（一覧にないID。通常は起きない）は、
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
