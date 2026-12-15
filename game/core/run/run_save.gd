class_name RunSave
extends RefCounted
## ランの自動保存・中断再開のルール：いつ保存するか（action_for）と、何をどの形で保存し、どう戻すか（write・read）。
## ファイルの読み書きは呼び出し側が行う（書き込みは原子的に）。
##
## 形式はUTF-8のJSONで、先頭に形式名と版を持つ。保存するのはランの状態（RunState）の値すべてで、マップ・入ったマスで確定した敵と種・乱数の状態を
## そのまま持つので、戻したランは敵・イベント・抽選を引き直さない。キーは camelCase、列挙は名前の文字列で書く。
## 符号なし64ビットの値（戦闘の種・乱数の状態）は、符号なしの10進の整数で書く。
##
## 版違い・破損の扱い：形式名が違う・JSONとして読めない・必須項目が欠ける・知らない項目がある・値の型や範囲が違う・ゲームの中身にないIDがある・
## 保存地点として成り立たない値の組（道順がつながらない、段階とマスが合わないなど）は CORRUPT、
## 版が今の版と違えば VERSION_MISMATCH として返し、どちらも続きからは再開させない。
## 古い版からの移行は行わない。
##
## 版2（カード獲得・報酬 #58）：次に獲得するカードの個体ID（nextCardId）を加えた。獲得で増えるデッキ・控えのカードと所持金は、これまでの項目で保存される。
## 版3（特殊マナ #89）：恒久袋のマナ1個ごとに強化（enhancement："None"・"Attack"・"Defense"）を加えた。戦闘中の爆弾・白・袋改変は戦闘限りで保存しない。
## 版4（行商人 #97）：ラン全体で持つリロールの状態（shopFreeRerollUsed：無料リロールを使ったか、shopPaidRerolls：有料リロールの回数）を加えた。店内の商品は保存しない（店内は保存地点ではない）。
## 版5（治癒の泉 #98）：ラン全体で持つ有料回復の回数（springPaidHeals）を加えた。泉の入場時の無料回復の記録は保存しない（泉の中は保存地点ではない）。
## 強化したカードは既存の deck・reserve の upgraded で保存される。

## 形式名。この形式のファイルかを見分ける。
const FORMAT: String = "throne-of-succession.run"
## 形式の版。保存する値の構成・意味を変えたら上げる。
const VERSION: int = 5


## 今の段階で保存データをどうするか（RunSaveAction）。保存地点はラン開始直後・戦闘開始前・マップ復帰時で、
## どれもマップを選ぶ段階か戦闘の開始待ちの段階にあたる。イベント中・報酬選択中は保存しない（中断したら、そのマスに入る前の保存地点から再開する）。
## ランが終わったら削除する。
static func action_for(run: RunState) -> int:
	match run.phase:
		RunPhase.MAP, RunPhase.BATTLE:
			return RunSaveAction.WRITE
		RunPhase.EVENT, RunPhase.REWARD:
			return RunSaveAction.KEEP
	return RunSaveAction.DELETE


## ランを保存データの文字列にする。保存地点にいない（action_for が WRITE でない）なら、push_error して空文字を返す。
static func write(run: RunState) -> String:
	if action_for(run) != RunSaveAction.WRITE:
		push_error("今の段階（%s）は保存地点ではありません。" % RunPhase.to_name(run.phase))
		return ""

	var state: RandomState = run.random_state
	var encounter: Variant = null
	if run.current_encounter != null:
		var e: Encounter = run.current_encounter
		encounter = {
			"row": e.node.row,
			"lane": e.node.lane,
			"enemy": _nullable(e.enemy),
			"seed": _u64(e.seed_value),
		}
	var data: Dictionary = {
		"format": FORMAT,
		"version": VERSION,
		"hero": {"style": CardStyle.to_name(run.hero.style), "name": run.hero.name, "appearance": run.hero.appearance},
		"hp": run.hp,
		"gold": run.gold,
		"deck": run.deck.map(_card_data),
		"reserve": run.reserve.map(_card_data),
		"nextCardId": run.next_card_id,
		"bag": run.bag.map(func(m: PermanentMana) -> Dictionary: return {"id": m.id, "color": ManaColor.to_name(m.color), "enhancement": ManaEnhancement.to_name(m.enhancement)}),
		"inscription": {
			"condition": run.inscription.condition,
			"conditionColor": null if run.inscription.condition_color == null else ManaColor.to_name(run.inscription.condition_color),
			"effect": run.inscription.effect,
		},
		"map": run.map.nodes.map(func(n: MapNode) -> Dictionary:
			return {"row": n.id.row, "lane": n.id.lane, "kind": MapNodeKind.to_name(n.kind), "enemy": _nullable(n.enemy)}),
		"route": run.route.map(func(id: MapNodeId) -> Dictionary: return {"row": id.row, "lane": id.lane}),
		"encounter": encounter,
		"lastNormalEnemy": _nullable(run.last_normal_enemy),
		"defeated": run.defeated,
		"playTimeTicks": run.play_time_ticks,
		"phase": RunPhase.to_name(run.phase),
		"random": [_u64(state.s0), _u64(state.s1), _u64(state.s2), _u64(state.s3)],
		"shopFreeRerollUsed": run.shop_free_reroll_used,
		"shopPaidRerolls": run.shop_paid_rerolls,
		"springPaidHeals": run.spring_paid_heals,
	}
	return StrictJson.stringify(data)


## 保存データの文字列からランを戻す。読めなければ理由を添えて返す（エラーにはしない）。
static func read(text: String, content: RunSaveContent) -> RunSaveLoad:
	if content == null or content.encounters == null or not content.is_known_card.is_valid() or not content.is_known_inscription.is_valid():
		push_error("保存データの照合先が指定されていません。")
		return RunSaveLoad.new(RunSaveStatus.CORRUPT, null, "照合先が指定されていません。")

	var parsed: Dictionary = StrictJson.parse(text)
	if not parsed["ok"]:
		return RunSaveLoad.new(RunSaveStatus.CORRUPT, null, parsed["error"])
	var root: Variant = parsed["value"]

	# 形式名を確かめてから版を読む。版が違えば、ほかの項目は読まない。
	if not (root is Dictionary) or not root.has("format") or not (root["format"] is String) or root["format"] != FORMAT:
		return RunSaveLoad.new(RunSaveStatus.CORRUPT, null, "この形式の保存データではありません。")
	var version: Variant = root.get("version")
	if not (version is int) or version < -2147483648 or version > 2147483647:
		return RunSaveLoad.new(RunSaveStatus.CORRUPT, null, "形式の版が読めません。")
	if version != VERSION:
		return RunSaveLoad.new(RunSaveStatus.VERSION_MISMATCH, null, "形式の版が違います（保存データ %d、今の版 %d）。" % [version, VERSION])

	var decoder := _Decoder.new()
	var run: RunState = _to_run(root, content, decoder)
	if run == null:
		return RunSaveLoad.new(RunSaveStatus.CORRUPT, null, decoder.error)
	return RunSaveLoad.new(RunSaveStatus.LOADED, run, "")


static func _to_run(root: Dictionary, content: RunSaveContent, d: _Decoder) -> RunState:
	var top: Dictionary = d.object(root, "", ["format", "version", "hero", "hp", "gold", "deck", "reserve", "nextCardId", "bag", "inscription", "map",
		"route", "encounter", "lastNormalEnemy", "defeated", "playTimeTicks", "phase", "random", "shopFreeRerollUsed", "shopPaidRerolls", "springPaidHeals"])
	if d.error != "":
		return null

	var hero_data: Dictionary = d.object(top["hero"], "hero", ["style", "name", "appearance"])
	var hero_style: int = d.enum_value(hero_data.get("style"), CardStyle.NAMES, "hero.style")
	var hero_name: String = d.text(hero_data.get("name"), "hero.name")
	var appearance: String = d.text(hero_data.get("appearance"), "hero.appearance")
	var hp: int = d.int32(top["hp"], "hp")
	var gold: int = d.int32(top["gold"], "gold")
	var deck: Array[RunCard] = _cards(d, top["deck"], "deck")
	var reserve: Array[RunCard] = _cards(d, top["reserve"], "reserve")
	var next_card_id: int = d.int32(top["nextCardId"], "nextCardId")

	var bag: Array[PermanentMana] = []
	for item in d.array(top["bag"], "bag"):
		var mana_data: Dictionary = d.object(item, "bag の要素", ["id", "color", "enhancement"])
		var mana := PermanentMana.new(d.int32(mana_data.get("id"), "bag.id"), d.enum_value(mana_data.get("color"), ManaColor.NAMES, "bag.color"),
			d.enum_value(mana_data.get("enhancement"), ManaEnhancement.NAMES, "bag.enhancement"))
		bag.append(mana)

	var inscription_data: Dictionary = d.object(top["inscription"], "inscription", ["condition", "conditionColor", "effect"])
	var inscription_color: Variant = null
	if inscription_data.get("conditionColor") != null:
		inscription_color = d.enum_value(inscription_data["conditionColor"], ManaColor.NAMES, "inscription.conditionColor")
	var inscription := Inscription.new(d.text(inscription_data.get("condition"), "inscription.condition"), inscription_color,
		d.text(inscription_data.get("effect"), "inscription.effect"))

	var nodes: Array[MapNode] = []
	for item in d.array(top["map"], "map"):
		var node_data: Dictionary = d.object(item, "map の要素", ["row", "lane", "kind", "enemy"])
		var node := MapNode.new(MapNodeId.new(d.int32(node_data.get("row"), "map.row"), d.int32(node_data.get("lane"), "map.lane")),
			d.enum_value(node_data.get("kind"), MapNodeKind.NAMES, "map.kind"), d.enemy_id(node_data.get("enemy"), "map.enemy"))
		nodes.append(node)

	var route: Array[MapNodeId] = []
	for item in d.array(top["route"], "route"):
		var position_data: Dictionary = d.object(item, "route の要素", ["row", "lane"])
		route.append(MapNodeId.new(d.int32(position_data.get("row"), "route.row"), d.int32(position_data.get("lane"), "route.lane")))

	var encounter: Encounter = null
	if top["encounter"] != null:
		var encounter_data: Dictionary = d.object(top["encounter"], "encounter", ["row", "lane", "enemy", "seed"])
		encounter = Encounter.new(MapNodeId.new(d.int32(encounter_data.get("row"), "encounter.row"), d.int32(encounter_data.get("lane"), "encounter.lane")),
			d.enemy_id(encounter_data.get("enemy"), "encounter.enemy"), d.uint64(encounter_data.get("seed"), "encounter.seed"))

	var last_normal_enemy: String = d.enemy_id(top["lastNormalEnemy"], "lastNormalEnemy")
	var defeated: int = d.int32(top["defeated"], "defeated")
	var play_time_ticks: int = d.int64(top["playTimeTicks"], "playTimeTicks")
	var phase: int = d.enum_value(top["phase"], RunPhase.NAMES, "phase")
	var shop_free_reroll_used: bool = d.boolean(top["shopFreeRerollUsed"], "shopFreeRerollUsed")
	var shop_paid_rerolls: int = d.int32(top["shopPaidRerolls"], "shopPaidRerolls")
	var spring_paid_heals: int = d.int32(top["springPaidHeals"], "springPaidHeals")
	var random_values: Array = d.array(top["random"], "random")
	if d.error == "" and random_values.size() != 4:
		d.fail("乱数の状態は4つの数です。")
	var random_state := RandomState.new()
	if d.error == "":
		random_state = RandomState.new(d.uint64(random_values[0], "random"), d.uint64(random_values[1], "random"),
			d.uint64(random_values[2], "random"), d.uint64(random_values[3], "random"))
	if d.error != "":
		return null

	# 列挙の値が定義済みか（数値で書かれた場合を含む）。
	if hero_style < 0 or phase < 0:
		d.fail("流派・段階・色のいずれかが正しくありません。")
		return null
	var hero_error: String = Hero.validate(hero_style, hero_name, appearance)
	if hero_error != "":
		d.fail(hero_error)
		return null
	for card in deck + reserve:
		if not CardId.is_valid(card.card):
			d.fail("カードの種類IDの書式が正しくありません：%s" % card.card)
			return null
	for card in deck + reserve:
		if not content.is_known_card.call(card.card):
			d.fail("定義にないカードがあります：%s" % card.card)
			return null
	if not InscriptionConditionId.is_valid(inscription.condition) or not InscriptionEffectId.is_valid(inscription.effect):
		d.fail("刻印のIDの書式が正しくありません。")
		return null
	if inscription.condition_color != null and inscription.condition_color < 0:
		d.fail("流派・段階・色のいずれかが正しくありません。")
		return null
	if not content.is_known_inscription.call(inscription):
		d.fail("定義にない刻印です。")
		return null
	for mana in bag:
		if mana.color < 0 or mana.enhancement < 0:
			d.fail("流派・段階・色のいずれかが正しくありません。")
			return null

	var map_error: String = RunMap.validate_nodes(nodes, content.encounters)
	if map_error != "":
		d.fail(map_error)
		return null
	var map: RunMap = RunMap.restore(nodes, content.encounters)
	var restored_hero: Hero = Hero.create(hero_style, hero_name, appearance)
	var restore_error: String = RunState.validate_restore(restored_hero, hp, gold, deck, reserve, next_card_id, bag, inscription, map, route, encounter,
		last_normal_enemy, defeated, play_time_ticks, phase, random_state, content.encounters, shop_free_reroll_used, shop_paid_rerolls, spring_paid_heals)
	if restore_error != "":
		d.fail(restore_error)
		return null
	return RunState.restore(restored_hero, hp, gold, deck, reserve, next_card_id, bag, inscription, map, route, encounter, last_normal_enemy, defeated,
		play_time_ticks, phase, random_state, content.encounters, shop_free_reroll_used, shop_paid_rerolls, spring_paid_heals)


static func _cards(d: _Decoder, value: Variant, label: String) -> Array[RunCard]:
	var cards: Array[RunCard] = []
	for item in d.array(value, label):
		var card_data: Dictionary = d.object(item, "%s の要素" % label, ["id", "card", "upgraded"])
		cards.append(RunCard.new(d.int32(card_data.get("id"), label + ".id"), d.text(card_data.get("card"), label + ".card"),
			d.boolean(card_data.get("upgraded"), label + ".upgraded")))
	return cards


static func _card_data(card: RunCard) -> Dictionary:
	return {"id": card.id, "card": card.card, "upgraded": card.is_upgraded}


# 空文字（未指定）は null で書く。
static func _nullable(value: String) -> Variant:
	return null if value == "" else value


# 符号なし64ビットのビット列を、符号なしの10進で書ける値にする。
static func _u64(bits: int) -> StrictJson.UInt64Literal:
	return StrictJson.UInt64Literal.new(bits)


## 保存データの各項目を、型・範囲を確かめながら読み出す。最初に見つかった不備を error に残し、以後の読み出しは何もしない。
class _Decoder extends RefCounted:
	var error: String = ""

	func fail(message: String) -> void:
		if error == "":
			error = message

	## 値が項目の組（Dictionary）で、必須の項目がすべてあり、知らない項目がないことを確かめて返す。
	func object(value: Variant, label: String, keys: Array[String]) -> Dictionary:
		if error != "":
			return {}
		var where: String = label if label != "" else "保存データ"
		if not (value is Dictionary):
			fail("%s が項目の組ではありません。" % where)
			return {}
		for key in keys:
			if not value.has(key):
				fail("%s に必須の項目がありません：%s" % [where, key])
				return {}
		for key in value:
			if not keys.has(key):
				fail("%s に知らない項目があります：%s" % [where, key])
				return {}
		return value

	func array(value: Variant, label: String) -> Array:
		if error != "":
			return []
		if not (value is Array):
			fail("%s が配列ではありません。" % label)
			return []
		return value

	func text(value: Variant, label: String) -> String:
		if error != "":
			return ""
		if not (value is String):
			fail("%s が文字列ではありません。" % label)
			return ""
		return value

	func boolean(value: Variant, label: String) -> bool:
		if error != "":
			return false
		if not (value is bool):
			fail("%s が真偽値ではありません。" % label)
			return false
		return value

	func int32(value: Variant, label: String) -> int:
		if error != "":
			return 0
		if not (value is int) or value < -2147483648 or value > 2147483647:
			fail("%s が整数ではないか、範囲外です。" % label)
			return 0
		return value

	func int64(value: Variant, label: String) -> int:
		if error != "":
			return 0
		if not (value is int):
			fail("%s が整数ではないか、範囲外です。" % label)
			return 0
		return value

	## 符号なし64ビットの整数。ビット列を符号付き整数で返す。
	func uint64(value: Variant, label: String) -> int:
		if error != "":
			return 0
		if value is int and value >= 0:
			return value
		if value is StrictJson.UInt64Literal:
			return value.bits
		fail("%s が符号なしの整数ではないか、範囲外です。" % label)
		return 0

	## 敵のID。null は未指定（空文字）、文字列は書式が正しいこと。
	func enemy_id(value: Variant, label: String) -> String:
		if error != "" or value == null:
			return ""
		if not (value is String) or not EnemyId.is_valid(value):
			fail("%s が敵のIDとして正しくありません。" % label)
			return ""
		return value

	## 列挙の値。名前（大文字小文字は区別しない）か整数で書かれる。値が定義済みかは呼び出し側が確かめ、名前が合わなければ不備にする。
	## 整数は範囲を確かめず、定義にない値は -1 にして返す（呼び出し側が不備として扱う）。
	func enum_value(value: Variant, names: Array[String], label: String) -> int:
		if error != "":
			return 0
		if value is String:
			for i in names.size():
				if names[i].to_lower() == value.to_lower():
					return i
			fail("%s の名前が正しくありません：%s" % [label, value])
			return 0
		if value is int:
			return value if value >= 0 and value < names.size() else -1
		fail("%s が名前でも整数でもありません。" % label)
		return 0
