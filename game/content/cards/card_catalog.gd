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

## 連刃：別のカードが敵のHPまたはバリアを削っていれば、増えたダメージ。
static var chain_blade: CardDefinition = CardDefinition.create("chain_blade", "連刃", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED], ChainBladeEffect.create(Upgradable.new(4, 6), Upgradable.new(7, 9)))
## 終撃：基礎値に、使用前にこの自ターンに使った別のカードの枚数×4を足す。
static var finisher: CardDefinition = CardDefinition.create("finisher", "終撃", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED, CostSlot.RED], FinisherEffect.create(Upgradable.new(4, 7), 4))
static var king_cleave: CardDefinition = _fixed("king_cleave", "王断", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED, CostSlot.RED, CostSlot.RED], Upgradable.new(18, 22))
## 点火：補助だが直接ダメージがある（攻撃カードの条件には該当しない）。
static var ignite: CardDefinition = CardDefinition.create("ignite", "点火", CardKind.SUPPORT, CardStyle.POWER, [CostSlot.YELLOW], IgniteEffect.create(Upgradable.new(1, 3)))
static var intercept: CardDefinition = CardDefinition.create("intercept", "迎撃", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.BLUE, CostSlot.ANY], InterceptEffect.create(Upgradable.new(5, 7), Upgradable.new(8, 9)))
static var barrier_release: CardDefinition = CardDefinition.create("barrier_release", "護壁解放", CardKind.ATTACK, CardStyle.GUARD, [CostSlot.RED, CostSlot.ANY], BarrierReleaseEffect.create(Upgradable.new(8, 11)))
static var barrier_extend: CardDefinition = CardDefinition.create("barrier_extend", "結界展延", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.YELLOW], BarrierExtendEffect.create(Upgradable.new(3, 5)))
static var shield_bash: CardDefinition = CardDefinition.create("shield_bash", "盾打", CardKind.ATTACK, CardStyle.GUARD, [CostSlot.RED], ShieldBashEffect.create(Upgradable.new(3, 5), Upgradable.new(10, 12)))
## 残心：迎撃の待機中だけ使える。
static var zanshin: CardDefinition = CardDefinition.create("zanshin", "残心", CardKind.SUPPORT, CardStyle.GUARD, [CostSlot.BLUE], ZanshinEffect.create(Upgradable.new(0, 2)))
## 剥奪：敵のマナプールの1個を選んで破壊する（空なら代わりにバリア4）。
static var deprive: CardDefinition = CardDefinition.create("deprive", "剥奪", CardKind.ATTACK, CardStyle.TECHNIQUE, [CostSlot.YELLOW, CostSlot.BLUE], DepriveEffect.create(Upgradable.new(5, 8), 4))
## 天尽（レア）：強化は特殊強化（追加ダメージの変換100%）。
static var tenjin: CardDefinition = CardDefinition.create("tenjin", "天尽", CardKind.ATTACK, CardStyle.POWER, [CostSlot.RED, CostSlot.RED], TenjinEffect.create([10, 18, 25, 31] as Array[int], 6, 2, Upgradable.new(50, 100)))
## 戦火（レア）：強化は特殊強化（初回+3、以後攻撃カードを使うごとに次の加算+1）。
static var warfire: CardDefinition = CardDefinition.create("warfire", "戦火", CardKind.SUPPORT, CardStyle.POWER, [CostSlot.YELLOW], WarfireEffect.create(3, Upgradable.new(0, 1)))
## 鏡界（レア）：強化は特殊強化（保存上限の撤廃）。
static var mirror_realm: CardDefinition = CardDefinition.create("mirror_realm", "鏡界", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.BLUE, CostSlot.BLUE], MirrorRealmEffect.create(Upgradable.new(15, -1)))
## 守護の誓い（レア）：強化は特殊強化（自ターン終了時の現バリアの半分を通常ダメージに）。
static var guardian_oath: CardDefinition = CardDefinition.create("guardian_oath", "守護の誓い", CardKind.DEFENSE, CardStyle.GUARD, [CostSlot.BLUE], GuardianOathEffect.create(3, 2, Upgradable.new(false, true)))

## 爆撃：相手の現在の袋の1個を爆弾にする。爆発は通常5、強化後8。
static var bombard: CardDefinition = CardDefinition.create("bombard", "爆撃", CardKind.SUPPORT, CardStyle.TECHNIQUE, [CostSlot.YELLOW, CostSlot.RED], BombardEffect.new())
## 再編：自分の袋の候補（通常2・強化後3）から1個を選び、通常色へ変える。
static var reorganize: CardDefinition = CardDefinition.create("reorganize", "再編", CardKind.SUPPORT, CardStyle.TECHNIQUE, [CostSlot.YELLOW], ReorganizeEffect.create(Upgradable.new(2, 3)))
## 調律（レア）：強化は特殊強化（追加抽選の前に引く色を指定）。
static var tune: CardDefinition = CardDefinition.create("tune", "調律", CardKind.SUPPORT, CardStyle.TECHNIQUE, [CostSlot.YELLOW], TuneEffect.create(Upgradable.new(false, true)))
## 三原色（レア）：強化は特殊強化（20ダメージ、補充後も白を維持）。
static var three_colors: CardDefinition = CardDefinition.create("three_colors", "三原色", CardKind.ATTACK, CardStyle.TECHNIQUE, [CostSlot.YELLOW], ThreeColorsEffect.create(Upgradable.new(15, 20)))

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
	var definitions: Array[CardDefinition] = [
		basic_attack, basic_defense, basic_support, slash, heavy_blow, ward, power_strike, parry, branch_art, amplify,
		chain_blade, finisher, king_cleave, ignite, intercept, barrier_release, barrier_extend, shield_bash, zanshin, deprive,
		tenjin, warfire, mirror_realm, guardian_oath, bombard, reorganize, tune, three_colors,
	]
	for definition in definitions:
		_by_id[definition.id] = definition
	definitions.make_read_only()
	_all = definitions


# 数値だけのカード（FixedEffect）を1行で書くための補助。指定しない数値は0。
static func _fixed(id: String, card_name: String, kind: int, style: int, cost: Array[int], damage: Upgradable = null, barrier: Upgradable = null) -> CardDefinition:
	return CardDefinition.create(id, card_name, kind, style, cost, FixedEffect.create(damage, barrier))
