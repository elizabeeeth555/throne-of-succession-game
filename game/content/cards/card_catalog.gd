class_name CardCatalog
extends RefCounted
## ゲームで使うカードの定義の一覧と、種類IDからの取得。

static var basic_attack: CardDefinition = _fixed("basic_attack", "基本攻撃", CardKind.ATTACK, CardStyle.COMMON, [CostSlot.RED], Upgradable.new(4, 6))
static var basic_defense: CardDefinition = _fixed("basic_defense", "基本防御", CardKind.DEFENSE, CardStyle.COMMON, [CostSlot.BLUE], null, Upgradable.new(3, 5))
static var slash: CardDefinition = _fixed("slash", "斬撃", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED], Upgradable.new(5, 7))
static var heavy_blow: CardDefinition = _fixed("heavy_blow", "重撃", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED, CostSlot.RED], Upgradable.new(11, 14))
## 結界。基本防御とは別のカード。
static var ward: CardDefinition = _fixed("ward", "結界", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.BLUE], null, Upgradable.new(4, 6))
static var power_strike: CardDefinition = _fixed("power_strike", "強撃", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED, CostSlot.ANY], Upgradable.new(9, 12))
static var basic_support: CardDefinition = CardDefinition.create("basic_support", "基本補助", CardKind.SUPPORT, CardStyle.COMMON, [CostSlot.YELLOW], BasicSupportEffect.create(Upgradable.new(2, 3)))
## 増幅：次の正の直接ダメージの基礎値を1.5倍→強化後1.8倍（切り捨て）、次の自ターン終了まで。バリアは対象外。
## 初代王のデッキでは通常版を使う。王は流派に属さないので、流派はカード表の分類（技）に合わせる。
static var amplify: CardDefinition = CardDefinition.create("amplify", "増幅", CardKind.SUPPORT, CardStyle.TECHNIQUE, [CostSlot.YELLOW, CostSlot.ANY], AmplifyEffect.create(Upgradable.new(150, 180)))
static var parry: CardDefinition = CardDefinition.create("parry", "受け流し", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.BLUE], ParryEffect.create(Upgradable.new(3, 5)))
static var branch_art: CardDefinition = CardDefinition.create("branch_art", "分岐術", CardKind.SUPPORT, CardStyle.TECHNIQUE, [CostSlot.YELLOW, CostSlot.ANY], BranchArtEffect.create(
	BranchOutcome.create(Upgradable.new(8, 11)),
	BranchOutcome.create(null, Upgradable.new(7, 10)),
	BranchOutcome.create(Upgradable.new(4, 6), Upgradable.new(3, 4), 1)))

static var _all: Array[CardDefinition] = []
static var _by_id: Dictionary = {}


## すべての定義（読み取り専用）。
static func all() -> Array[CardDefinition]:
	_ensure_index()
	return _all


## 種類IDの定義があるか。
static func contains(id: String) -> bool:
	_ensure_index()
	return _by_id.has(id)


## 種類IDから定義を引く。カタログにない種類IDなら push_error して null。
static func get_definition(id: String) -> CardDefinition:
	_ensure_index()
	if not _by_id.has(id):
		push_error("種類ID %s のカードはありません。" % id)
		return null
	return _by_id[id]


static func _ensure_index() -> void:
	if not _all.is_empty():
		return
	var definitions: Array[CardDefinition] = [basic_attack, basic_defense, basic_support, slash, heavy_blow, ward, power_strike, parry, branch_art, amplify]
	for definition in definitions:
		_by_id[definition.id] = definition
	definitions.make_read_only()
	_all = definitions


# 数値だけのカード（FixedEffect）を1行で書くための補助。指定しない数値は0。
static func _fixed(id: String, card_name: String, kind: int, style: int, cost: Array[int], damage: Upgradable = null, barrier: Upgradable = null) -> CardDefinition:
	return CardDefinition.create(id, card_name, kind, style, cost, FixedEffect.create(damage, barrier))
