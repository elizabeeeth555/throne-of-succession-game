class_name RunState
extends RefCounted
## 1回のランの状態。画面や定義オブジェクトへの参照は持たず、IDと値だけで表す（保存できる形）。
## 乱数の状態もここに持ち、抽選のたびに進めた状態を書き戻す。
## 操作（move_to・finish_battle など）は、できない状態・値のときは何も変えずに理由の文字列を返す（成功なら空文字）。

## 英雄の最大HP・初期HP。
const MAX_HP: int = 40
## 初期所持金。
const STARTING_GOLD: int = 0
## 通常戦・エリート戦の勝利後に回復するHP。
const VICTORY_HEAL: int = 2
## プレイ時間の1秒あたりの刻み（100ナノ秒単位）。
const TICKS_PER_SECOND: int = 10_000_000

# 英雄の戦闘での値（英雄の通常抽選3個、プール最大2）。
const _HERO_DRAW_COUNT: int = 3
const _HERO_MAX_POOL_SIZE: int = 2
# 初期袋の色ごとの個数（赤3青3黄3）。
const _STARTING_MANA_PER_COLOR: int = 3

var hero: Hero
var hp: int = 0
var gold: int = 0
## 戦闘デッキ（編成順。戦闘の表示順になる）。読み取り専用の写し。
var deck: Array[RunCard]:
	get:
		return _read_only(_deck)
## 控え。読み取り専用の写し。
var reserve: Array[RunCard]:
	get:
		return _read_only(_reserve)
## 恒久袋。戦闘中の袋の変化はここへ書き戻さない。読み取り専用の写し。
var bag: Array[PermanentMana]:
	get:
		return _read_only(_bag)
## 次に獲得するカードに付ける個体ID。獲得のたびに1ずつ増える（交換で手放したカードのIDは再利用しない）。
var next_card_id: int = 1
var inscription: Inscription
var map: RunMap
## 入ったマス（入った順）。読み取り専用の写し。
var route: Array[MapNodeId]:
	get:
		return _read_only(_route)
## 現在地。ランの開始直後（まだどのマスにも入っていない）は null。
var current: MapNodeId:
	get:
		return null if _route.is_empty() else _route[-1]
## 今選べる次のマス（現在地から接続された次のマス）。マップを選ぶ段階でなければ空。
var choices: Array[MapNode]:
	get:
		if phase != RunPhase.MAP:
			var none: Array[MapNode] = []
			return none
		return map.next_of(current)
## 今いるマスで確定した内容。ランの開始直後は null。
var current_encounter: Encounter = null
## 直前の通常戦の敵。同じ通常敵の連戦を避けるために使う。まだなければ空文字。
var last_normal_enemy: String = ""
## 撃破数（通常敵・エリート・王の合計）。
var defeated: int = 0
## ラン中のプレイ時間の累積（100ナノ秒単位の刻み）。
var play_time_ticks: int = 0
var phase: int = RunPhase.MAP
## 提示中のカード候補。通常戦・エリート戦に勝った直後（REWARD）と、カード獲得イベントで流派を選んだ後に入る。なければ null。保存しない。
var reward_offer: RewardOffer = null
## 刻印工房（M4-INS-002）で提示中の候補。刻印工房に入って begin_inscription_workshop を呼んだ後に入る。保存しない。
var inscription_offer: InscriptionOffer = null
## 行商人（M4-SHOP-001）の今の商品。行商人に入って begin_merchant を呼んだ後に入る。保存しない。
var shop_offer: ShopOffer = null
## 無料リロール（ラン最初の1回）を使い終えたか。ラン全体で持ち、保存する。
var shop_free_reroll_used: bool = false
## 有料リロールを行った回数（n。次の有料リロールは n＋1 回目）。ラン全体で持ち、保存する。
var shop_paid_rerolls: int = 0
## 治癒の泉（M4-SHOP-002）の入場時の無料回復で実際に回復した量。泉に入って begin_spring を呼ぶまでは -1（まだ入っていない）。保存しない。
var spring_free_healed: int = -1
## 王門の支度場（M4-SHOP-003）で、泉に2回目以降に入ったか（無料回復は王門で最初の利用時だけなので、2回目以降は無料回復がない）。保存しない。
var spring_revisited: bool = false
## 王門の支度場で今いる施設（GateFacility）。王門の広間（施設を選ぶ画面）にいるときは NONE。王門でなければ NONE。保存しない（王門の中は保存地点ではない）。
var gate_facility: int = GateFacility.NONE
## 治癒の泉の有料回復を行った回数（n。次の有料回復は n＋1 回目）。ラン全体で持ち（施設間で共有）、保存する。
var spring_paid_heals: int = 0
## ランの終わり方（RunOutcome）。終わっていなければ null。
var outcome: Variant = null
## 乱数の状態（次の抽選に使う）。写しで、書き換えてもランの状態は変わらない。
var random_state: RandomState:
	get:
		return RandomState.new(_random_state.s0, _random_state.s1, _random_state.s2, _random_state.s3)

var _deck: Array[RunCard] = []
var _reserve: Array[RunCard] = []
var _bag: Array[PermanentMana] = []
var _route: Array[MapNodeId] = []
var _random_state: RandomState


## ランを始める：HP40・所持金0・恒久袋は赤3青3黄3・控えは空で、初期デッキと初期刻印は kit から。
## マップはここで一度だけ生成して固定する。seed_value はランの乱数の種（符号なし64ビットのビット列）で、
## 同じ種・同じ操作なら同じ経過になる。引数が null なら push_error して null。
static func start(p_hero: Hero, kit: StarterKit, encounters: EncounterTable, seed_value: int) -> RunState:
	if p_hero == null or kit == null or encounters == null:
		push_error("英雄・初期構成・敵の候補のいずれかが指定されていません。")
		return null

	var random := DeterministicRandom.from_seed(seed_value)
	var run := RunState.new()
	run.hero = p_hero
	run.map = RunMap.generate(encounters, random)
	for i in kit.deck.size():
		run._deck.append(RunCard.new(i + 1, kit.deck[i], false))
	run.next_card_id = kit.deck.size() + 1
	var next_id: int = 1
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		for i in _STARTING_MANA_PER_COLOR:
			run._bag.append(PermanentMana.new(next_id, color))
			next_id += 1
	run.hp = MAX_HP
	run.gold = STARTING_GOLD
	run.inscription = kit.inscription
	run._random_state = random.get_state()
	return run


## 保存地点の値の組が、ランの状態として成り立つかを確かめ、成り立たない理由を返す（成り立つなら空文字）。
## 保存地点（マップを選ぶ段階・戦闘の開始前）として成り立たない値の組は、壊れた保存データとして受け付けない。
static func validate_restore(
		p_hero: Hero, p_hp: int, p_gold: int, p_deck: Array[RunCard], p_reserve: Array[RunCard], p_next_card_id: int, p_bag: Array[PermanentMana],
		p_inscription: Inscription, p_map: RunMap, p_route: Array[MapNodeId], p_encounter: Encounter, p_last_normal_enemy: String,
		p_defeated: int, p_play_time_ticks: int, p_phase: int, p_random_state: RandomState, encounters: EncounterTable,
		p_shop_free_reroll_used: bool = false, p_shop_paid_rerolls: int = 0, p_spring_paid_heals: int = 0) -> String:
	if p_spring_paid_heals < 0:
		return "泉の有料回復回数が負です：%d" % p_spring_paid_heals
	if p_shop_paid_rerolls < 0:
		return "行商人の有料リロール回数が負です：%d" % p_shop_paid_rerolls
	if p_shop_paid_rerolls > 0 and not p_shop_free_reroll_used:
		return "無料リロールを使っていないのに有料リロールの回数があります。"
	if p_hp < 1 or p_hp > MAX_HP:
		return "HPが範囲外です：%d" % p_hp
	if p_gold < 0:
		return "所持金が負です：%d" % p_gold
	if p_deck.size() != StarterKit.DECK_SIZE:
		return "デッキが%d枚ではありません：%d枚" % [StarterKit.DECK_SIZE, p_deck.size()]
	if p_deck.size() + p_reserve.size() > RewardRules.MAX_CARDS:
		return "所持カードが上限（%d枚）を超えています：%d枚" % [RewardRules.MAX_CARDS, p_deck.size() + p_reserve.size()]
	var card_ids: Dictionary = {}
	var names: Array[String] = []
	var highest_id: int = 0
	for card in p_deck + p_reserve:
		if card.id <= 0 or not CardId.is_valid(card.card):
			return "カードの個体IDまたは種類IDが正しくありません。"
		card_ids[card.id] = true
		names.append(card.card)
		highest_id = maxi(highest_id, card.id)
	if card_ids.size() != p_deck.size() + p_reserve.size():
		return "同じ個体IDのカードがあります。"
	for card_name in names:
		if names.count(card_name) > RewardRules.MAX_SAME_NAME:
			return "同名のカードが上限（%d枚）を超えています：%s" % [RewardRules.MAX_SAME_NAME, card_name]
	if p_next_card_id <= highest_id:
		return "次のカードの個体IDが所持カードのIDと重なります：%d" % p_next_card_id
	if p_bag.is_empty():
		return "恒久袋が空です。"
	var mana_ids: Dictionary = {}
	for mana in p_bag:
		if mana.id <= 0 or not ManaColor.is_defined(mana.color) or not ManaEnhancement.is_defined(mana.enhancement):
			return "恒久袋のマナの個体ID・色・強化が正しくありません。"
		mana_ids[mana.id] = true
	if mana_ids.size() != p_bag.size():
		return "同じ個体IDのマナがあります。"
	if not InscriptionConditionId.is_valid(p_inscription.condition) or not InscriptionEffectId.is_valid(p_inscription.effect):
		return "刻印の条件または効果のIDが指定されていません。"
	if p_inscription.condition_color != null and not (p_inscription.condition_color is int and ManaColor.is_defined(p_inscription.condition_color)):
		return "刻印の色が正しくありません。"
	if p_play_time_ticks < 0:
		return "プレイ時間が負です。"
	if not p_random_state.is_valid():
		return "乱数の状態がすべて0です。"
	if p_phase != RunPhase.MAP and p_phase != RunPhase.BATTLE:
		return "保存地点ではない段階です：%d" % p_phase

	var previous: MapNodeId = null
	for id in p_route:
		var connected: bool = p_map.next_of(previous).any(func(n: MapNode) -> bool: return n.id.equals(id))
		if not connected:
			return "道順が接続されていません：%s" % id
		previous = id

	var battles: int = 0
	for id in p_route:
		if p_map.node_at(id).is_battle():
			battles += 1
	if previous == null:
		if not (p_phase == RunPhase.MAP and p_encounter == null and p_last_normal_enemy == "" and p_defeated == 0):
			return "出発前の状態が正しくありません。"
		return ""

	var node: MapNode = p_map.node_at(previous)
	if p_encounter == null or not p_encounter.node.equals(previous):
		return "今いるマスの確定内容がないか、現在地と合いません。"
	var enemy_is_valid: bool
	match node.kind:
		MapNodeKind.NORMAL_BATTLE:
			enemy_is_valid = p_encounter.enemy != "" and _is_normal_candidate(p_encounter.enemy, previous.row, encounters)
		MapNodeKind.ELITE_BATTLE, MapNodeKind.KING_BATTLE:
			enemy_is_valid = p_encounter.enemy == node.enemy
		_:
			enemy_is_valid = p_encounter.enemy == ""
	if not enemy_is_valid:
		return "マス %s の敵が正しくありません。" % previous
	var phase_fits: bool = node.is_battle() if p_phase == RunPhase.BATTLE else node.kind != MapNodeKind.KING_BATTLE
	if not phase_fits:
		return "マス %s と段階（%d）が合いません。" % [previous, p_phase]
	if p_last_normal_enemy == "" or not _is_normal_candidate(p_last_normal_enemy, 0, encounters):
		return "直前の通常戦の敵が正しくありません。"

	# マップを選ぶ段階では入った戦闘にすべて勝っている（負けたらランは終わる）。戦闘の開始前は今の戦闘がまだ数えられていない。
	if p_defeated != battles - (1 if p_phase == RunPhase.BATTLE else 0):
		return "撃破数が道順と合いません：%d" % p_defeated
	return ""


## 保存地点の値からランを戻す。値はそのまま使い、敵・イベント・抽選は引き直さない。
## 値の組がランの状態として成り立たなければ（validate_restore）、push_error して null。
## 保存データを読むときは、先に validate_restore で確かめて理由を返す。
static func restore(
		p_hero: Hero, p_hp: int, p_gold: int, p_deck: Array[RunCard], p_reserve: Array[RunCard], p_next_card_id: int, p_bag: Array[PermanentMana],
		p_inscription: Inscription, p_map: RunMap, p_route: Array[MapNodeId], p_encounter: Encounter, p_last_normal_enemy: String,
		p_defeated: int, p_play_time_ticks: int, p_phase: int, p_random_state: RandomState, encounters: EncounterTable,
		p_shop_free_reroll_used: bool = false, p_shop_paid_rerolls: int = 0, p_spring_paid_heals: int = 0) -> RunState:
	var error: String = validate_restore(p_hero, p_hp, p_gold, p_deck, p_reserve, p_next_card_id, p_bag, p_inscription, p_map, p_route, p_encounter,
		p_last_normal_enemy, p_defeated, p_play_time_ticks, p_phase, p_random_state, encounters, p_shop_free_reroll_used, p_shop_paid_rerolls,
		p_spring_paid_heals)
	if error != "":
		push_error(error)
		return null
	var run := RunState.new()
	run.hero = p_hero
	run.hp = p_hp
	run.gold = p_gold
	run._deck = p_deck.duplicate()
	run._reserve = p_reserve.duplicate()
	run.next_card_id = p_next_card_id
	run._bag = p_bag.duplicate()
	run.inscription = p_inscription
	run.map = p_map
	run._route = p_route.duplicate()
	run.current_encounter = p_encounter
	run.last_normal_enemy = p_last_normal_enemy
	run.defeated = p_defeated
	run.play_time_ticks = p_play_time_ticks
	run.phase = p_phase
	run._random_state = p_random_state
	run.shop_free_reroll_used = p_shop_free_reroll_used
	run.shop_paid_rerolls = p_shop_paid_rerolls
	run.spring_paid_heals = p_spring_paid_heals
	return run


## そのマスが閉じているか：まだ入っておらず、現在地からもう入れない（選ばなかった枝のマスなど）。入ったマスは閉じていない。
## マップにない位置なら push_error して false。
func is_closed(id: MapNodeId) -> bool:
	if not map.contains(id):
		push_error("マス %s はありません。" % id)
		return false
	for entered in _route:
		if entered.equals(id):
			return false
	return not map.can_reach(current, id)


## 現在地から接続された次のマスへ入る。入った時点で、戦闘のマスは敵と戦闘の種を、それ以外のマスはイベントの種を確定して記録する。
## 通常戦の敵は、その区間の候補から直前の通常戦の敵を除いて等確率に選ぶ（01は初戦固定の敵）。
## マップを選ぶ段階でない、または現在地から進めないマスなら、何も変えずに理由を返す。成功なら空文字。
func move_to(next: MapNodeId, encounters: EncounterTable) -> String:
	if encounters == null:
		return "敵の候補が指定されていません。"
	var phase_error: String = _require_phase(RunPhase.MAP)
	if phase_error != "":
		return phase_error
	var node: MapNode = null
	for candidate in map.next_of(current):
		if candidate.id.equals(next):
			node = candidate
	if node == null:
		return "現在地から %s へは進めません。" % next

	var random := DeterministicRandom.from_state(_random_state)
	var enemy: String = node.enemy
	if node.kind == MapNodeKind.NORMAL_BATTLE:
		enemy = _choose_normal_enemy(node.id.row, encounters, random)
	var encounter_seed: int = random.next_int64()
	_random_state = random.get_state()

	_route.append(node.id)
	reward_offer = null
	inscription_offer = null
	shop_offer = null
	spring_free_healed = -1
	spring_revisited = false
	gate_facility = GateFacility.NONE
	current_encounter = Encounter.new(node.id, enemy, encounter_seed)
	if node.kind == MapNodeKind.NORMAL_BATTLE:
		last_normal_enemy = enemy

	phase = RunPhase.BATTLE if node.is_battle() else RunPhase.EVENT
	return ""


## 今の戦闘で使う英雄の条件を作る。HPは今のHP、手札はデッキの編成順、袋は恒久袋の色（戦闘はここから新しい袋を作る）。
## resolve_card は種類ID（String）からカードの定義（CardDefinition）を引く関数（ゲームの中身のカタログ）。
## 戦闘の段階でない、または定義を引けないカードがあれば、push_error して null。
func create_hero_setup(resolve_card: Callable, resolve_inscription: Callable = Callable()) -> CombatantSetup:
	if not resolve_card.is_valid():
		push_error("カードの定義を引く関数が指定されていません。")
		return null
	var phase_error: String = _require_phase(RunPhase.BATTLE)
	if phase_error != "":
		push_error(phase_error)
		return null
	var hand: Array[Playable] = []
	for card in _deck:
		var definition: CardDefinition = resolve_card.call(card.card)
		if definition == null:
			push_error("カードの定義がありません：%s" % card.card)
			return null
		hand.append(CardInstance.new(card.id, definition, card.is_upgraded))
	var tokens: Array[int] = []
	for mana in _bag:
		tokens.append(mana.token())
	# 刻印は、解決する関数が渡されたときだけ戦闘に持ち込む（ルールの中身は content が持つ。省略なら発動しない）。
	var combat_inscription: CombatInscription = null
	if resolve_inscription.is_valid():
		combat_inscription = resolve_inscription.call(inscription)
		if combat_inscription == null:
			push_error("刻印を戦闘の定義にできません。")
			return null
	return CombatantSetup.new(hp, hand, tokens, _HERO_DRAW_COUNT, _HERO_MAX_POOL_SIZE, [] as Array[CombatantTrait], false, combat_inscription)


## 決着した戦闘の結果を反映する。英雄の勝利なら撃破数を数え、通常戦・エリート戦ならHPを2回復（最大40）してマップへ、
## 王戦ならランを勝利で終える。英雄のHPが0ならランを敗北（敵のHPも0なら相打ち）で終える。
## 通常戦・エリート戦の勝利では、通貨（20・35）を加え、カード候補を抽選して報酬の段階（REWARD）へ進む（M4-REWARD-001。獲得か見送りでマップへ）。
## デッキ・控え・恒久袋・刻印は戦闘で変えないので、戦闘から反映するのはHPだけ（戦闘中の袋の改変などは持ち越さない）。
## pool はカード候補の母集団。省略（null）なら候補なしで、報酬は見送りだけになる。
## 戦闘の段階でない、または戦闘が決着していなければ、何も変えずに理由を返す。成功なら空文字。
func finish_battle(battle: Battle, pool: RewardPool = null) -> String:
	if battle == null:
		return "戦闘が指定されていません。"
	if not battle.is_over():
		return "戦闘が決着していません。"
	return finish_battle_hp(battle.hero.hp, battle.enemy.hp, pool)


## 戦闘後の両陣営のHPから結果を反映する（finish_battle の本体）。エラーの扱いは finish_battle と同じ。
func finish_battle_hp(hero_hp: int, enemy_hp: int, pool: RewardPool = null) -> String:
	var phase_error: String = _require_phase(RunPhase.BATTLE)
	if phase_error != "":
		return phase_error
	if hero_hp < 0 or hero_hp > MAX_HP or enemy_hp < 0:
		return "HPが範囲外です：英雄 %d、敵 %d" % [hero_hp, enemy_hp]
	var winner: Variant = Battle.decide_winner(hero_hp, enemy_hp)
	if winner == null:
		return "どちらのHPも残っており、戦闘が決着していません。"

	hp = hero_hp
	if winner == Side.ENEMY:
		_end(RunOutcome.MUTUAL_DEFEAT if enemy_hp == 0 else RunOutcome.DEFEAT)
		return ""

	defeated += 1
	if map.node_at(current).kind == MapNodeKind.KING_BATTLE:
		_end(RunOutcome.VICTORY)
		return ""

	hp = mini(MAX_HP, hp + VICTORY_HEAL)
	var kind: int = map.node_at(current).kind
	var granted: int = RewardRules.gold_for(kind)
	gold += granted
	var cards: Array[String] = []
	if pool != null:
		var random := DeterministicRandom.from_state(_random_state)
		cards = RewardRules.draw_candidates(RewardRules.source_for(kind), pool, _owned_ids(), hero.style, random)
		_random_state = random.get_state()
	reward_offer = RewardOffer.new(RewardRules.source_for(kind), granted, -1, cards)
	phase = RunPhase.REWARD
	return ""


## 戦闘以外のマス（イベント・施設）を終えてマップへ戻る。イベントの段階でなければ、何も変えずに理由を返す。成功なら空文字。
func finish_event() -> String:
	var phase_error: String = _require_phase(RunPhase.EVENT)
	if phase_error != "":
		return phase_error
	reward_offer = null
	inscription_offer = null
	shop_offer = null
	spring_free_healed = -1
	spring_revisited = false
	gate_facility = GateFacility.NONE
	phase = RunPhase.MAP
	return ""


## 今がカード獲得イベント（M4-REWARD-001）か：カード獲得のマスに入っている段階。
func is_card_event() -> bool:
	return phase == RunPhase.EVENT and map.node_at(current).kind == MapNodeKind.CARD_ACQUISITION


## 今がマナ工房（M4-MANA-001）か：マナ工房のマスに入っている段階。
func is_mana_workshop() -> bool:
	return phase == RunPhase.EVENT and map.node_at(current).kind == MapNodeKind.MANA_WORKSHOP


## マナ工房で強化を付けられるマナがあるか（未強化のマナが1個以上）。なければ強化の選択は無効。
func can_enhance_mana() -> bool:
	return _bag.any(func(m: PermanentMana) -> bool: return m.enhancement == ManaEnhancement.NONE)


## マナ工房の無料の改造（1訪問1回）で、赤・青・黄のいずれか1個を恒久袋へ足し、マップへ戻る（袋の上限はない）。
## 足したマナの個体IDは袋の最大ID＋1。袋の変更は次の戦闘から反映される。
## マナ工房でない、または色が赤・青・黄でなければ、何も変えずに理由を返す。成功なら空文字。
func workshop_add_mana(color: int) -> String:
	var error: String = _require_mana_workshop()
	if error != "":
		return error
	if color != ManaColor.RED and color != ManaColor.BLUE and color != ManaColor.YELLOW:
		return "追加できるマナは赤・青・黄のいずれかです：%d" % color
	var next_id: int = 1
	for mana in _bag:
		next_id = maxi(next_id, mana.id + 1)
	_bag.append(PermanentMana.new(next_id, color))
	_finish_workshop()
	return ""


## マナ工房の無料の改造（1訪問1回）で、未強化のマナ1個に攻撃／防御強化を付けてマップへ戻る（強化済みのマナは再強化できない）。
## マナ工房でない、袋にないマナ、強化済み、強化が攻撃・防御でなければ、何も変えずに理由を返す。成功なら空文字。
func workshop_enhance_mana(mana_id: int, enhancement: int) -> String:
	var error: String = _require_mana_workshop()
	if error != "":
		return error
	if enhancement != ManaEnhancement.ATTACK and enhancement != ManaEnhancement.DEFENSE:
		return "付けられる強化は攻撃・防御のいずれかです：%d" % enhancement
	for i in _bag.size():
		var mana: PermanentMana = _bag[i]
		if mana.id != mana_id:
			continue
		if mana.enhancement != ManaEnhancement.NONE:
			return "強化済みのマナは再強化できません：%d" % mana_id
		_bag[i] = PermanentMana.new(mana.id, mana.color, enhancement)
		_finish_workshop()
		return ""
	return "袋にないマナです：%d" % mana_id


## 今が刻印工房（M4-INS-002）か：刻印工房のマスに入っている段階。
func is_inscription_workshop() -> bool:
	return phase == RunPhase.EVENT and map.node_at(current).kind == MapNodeKind.INSCRIPTION_WORKSHOP


## 刻印工房の条件候補を確定する：低・中・高から各1個（現条件は除く）。すでに候補があれば何もしない（引き直さない）。
## 刻印工房でなければ、何も変えずに理由を返す。成功なら空文字。
func begin_inscription_workshop(pool: InscriptionPool) -> String:
	if pool == null:
		return "刻印の母集団が指定されていません。"
	if not is_inscription_workshop():
		return "刻印工房ではありません。"
	if inscription_offer != null:
		return ""
	var random := DeterministicRandom.from_state(_random_state)
	var picked: Array[String] = []
	for tier in InscriptionPool.Tier.size():
		picked.append(_draw_without(pool.conditions_in(tier), [inscription.condition], random))
	_random_state = random.get_state()
	inscription_offer = InscriptionOffer.new(picked)
	return ""


## 刻印工房の条件を確定し、効果候補を引く。条件は候補3個か現条件の維持から選ぶ。確定後は条件を選び直せない。
## 同調（色を指定する条件）を新しく選ぶには color（赤・青・黄）が要る。現条件が同調のまま維持するなら color は省略（色を維持）か赤・青・黄（色の調整）。
## 色を持たない条件に color は指定できない。効果候補は新しい条件の難度の区分比率で、現効果を除いて重複なしの2個。
## 刻印工房の条件の段階でない、候補にない条件、色が合わない場合は、何も変えずに理由を返す。成功なら空文字。
func choose_inscription_condition(pool: InscriptionPool, condition: String, color: Variant = null) -> String:
	if pool == null:
		return "刻印の母集団が指定されていません。"
	var error: String = _require_inscription_stage(InscriptionOffer.Stage.CONDITION)
	if error != "":
		return error
	var keeps: bool = condition == inscription.condition
	if not keeps and not inscription_offer.conditions.has(condition):
		return "候補にない条件です：%s" % condition
	var final_color: Variant = null
	if pool.needs_color(condition):
		var kept: bool = keeps and color == null
		if kept:
			final_color = inscription.condition_color
		elif color is int and (color == ManaColor.RED or color == ManaColor.BLUE or color == ManaColor.YELLOW):
			final_color = color
		else:
			return "同調には色（赤・青・黄）を指定してください。"
	elif color != null:
		return "この条件には色を指定できません：%s" % condition

	var random := DeterministicRandom.from_state(_random_state)
	var percents: Array = InscriptionPool.CATEGORY_PERCENTS[pool.tier_of(condition)]
	var picked: Array[String] = []
	for i in 2:
		var roll: int = random.next_below(100)
		var category: int = 0
		var threshold: int = percents[0]
		while roll >= threshold and category < percents.size() - 1:
			category += 1
			threshold += percents[category]
		picked.append(_draw_without(pool.effects_in(category), [inscription.effect] + picked, random))
	_random_state = random.get_state()
	var offer := InscriptionOffer.new(inscription_offer.conditions)
	offer.stage = InscriptionOffer.Stage.EFFECT
	offer.condition = condition
	offer.condition_color = final_color
	offer.effects = picked
	offer.effects.make_read_only()
	inscription_offer = offer
	return ""


## 刻印工房の効果を確定する（必ず効果候補2個のどちらかへ交換）。確定した条件・色と効果で刻印を置き換えてマップへ戻る。刻印の変更は次の戦闘から反映される。
## 刻印工房の効果の段階でない、候補にない効果は、何も変えずに理由を返す。成功なら空文字。
func choose_inscription_effect(effect: String) -> String:
	var error: String = _require_inscription_stage(InscriptionOffer.Stage.EFFECT)
	if error != "":
		return error
	if not inscription_offer.effects.has(effect):
		return "候補にない効果です：%s" % effect
	inscription = Inscription.new(inscription_offer.condition, inscription_offer.condition_color, effect)
	inscription_offer = null
	_finish_workshop()
	return ""


## 今が行商人（M4-SHOP-001）か：行商人のマスに入っている段階。
## 王門の支度場（M4-SHOP-003）の行商人の中も含む。
func is_merchant() -> bool:
	if phase != RunPhase.EVENT:
		return false
	var kind: int = map.node_at(current).kind
	return kind == MapNodeKind.MERCHANT or (kind == MapNodeKind.KINGS_GATE and gate_facility == GateFacility.MERCHANT)


## 行商人の商品3枠を確定する（M4-REWARD-001の抽選。行商人は保証なし）。すでに商品があれば何もしない（引き直さない）。
## 行商人でなければ、何も変えずに理由を返す。成功なら空文字。
func begin_merchant(pool: RewardPool) -> String:
	if pool == null:
		return "カード候補の母集団が指定されていません。"
	if not is_merchant():
		return "行商人ではありません。"
	if shop_offer != null:
		return ""
	shop_offer = ShopOffer.new()
	_draw_into_open_slots(pool)
	return ""


## 次のリロールの価格（ラン最初の1回は0）。
func next_reroll_price() -> int:
	return ShopRules.next_reroll_price(shop_free_reroll_used, shop_paid_rerolls)


## カード1枚（個体ID）の強化価格（通常35・レア50）。所持していないカードなら -1。
func upgrade_price(card_id: int, pool: RewardPool) -> int:
	var slot: Array = _find_card(card_id)
	if slot.is_empty() or pool == null:
		return -1
	var card: RunCard = slot[0][slot[1]]
	return ShopRules.RARE_UPGRADE_PRICE if pool.rares().has(card.card) else ShopRules.UPGRADE_PRICE


## 商品の1枠を購入して控えへ加える（強化なし）。所持カードが上限（9枚）のときは replace_card_id のカード（デッキか控えの既存の1枚）と交換する
## （交換されたカードは同じ位置に新しいカードが入る）。購入後も店内に残り、その枠は空になる。
## 行商人でない・商品がない・枠が範囲外か空・通貨不足・同名の所持上限・交換の指定が合わない場合は、何も変えずに理由を返す。成功なら空文字。
func merchant_buy(slot: int, replace_card_id: int = 0) -> String:
	var error: String = _require_merchant()
	if error != "":
		return error
	if slot < 0 or slot >= shop_offer.slots.size():
		return "商品の番号が範囲外です：%d" % slot
	var card_name: String = shop_offer.slots[slot]
	if shop_offer.purchased[slot] or card_name == "":
		return "その枠に商品はありません：%d" % slot
	if gold < ShopRules.BUY_PRICE:
		return "所持金が足りません：%d（必要 %d）" % [gold, ShopRules.BUY_PRICE]
	if RewardRules.is_owned_up_to_limit(card_name, _owned_ids()):
		return "同名のカードを上限まで所持しています：%s" % card_name
	var card := RunCard.new(next_card_id, card_name, false)
	if needs_exchange():
		var found: Array = _find_card(replace_card_id)
		if found.is_empty():
			return "交換するカードを指定してください。"
		var holder: Array[RunCard] = found[0]
		holder[found[1]] = card
	elif replace_card_id != 0:
		return "上限未満なので交換するカードは指定できません。"
	else:
		_reserve.append(card)
	next_card_id += 1
	gold -= ShopRules.BUY_PRICE
	shop_offer.slots[slot] = ""
	shop_offer.purchased[slot] = true
	return ""


## 所持カード1枚（個体ID）を強化する（通常35・レア50、1個体につき1回）。強化はデッキ・控えのどちらのカードにも付けられ、店内に残る。
## 行商人でない・所持していない・強化済み・通貨不足は、何も変えずに理由を返す。成功なら空文字。
func merchant_upgrade(card_id: int, pool: RewardPool) -> String:
	var error: String = _require_merchant()
	if error != "":
		return error
	if pool == null:
		return "カード候補の母集団が指定されていません。"
	var found: Array = _find_card(card_id)
	if found.is_empty():
		return "所持していないカードです：%d" % card_id
	var holder: Array[RunCard] = found[0]
	var card: RunCard = holder[found[1]]
	if card.is_upgraded:
		return "強化済みのカードです：%d" % card_id
	var price: int = upgrade_price(card_id, pool)
	if gold < price:
		return "所持金が足りません：%d（必要 %d）" % [gold, price]
	holder[found[1]] = RunCard.new(card.id, card.card, true)
	gold -= price
	return ""


## 未購入の枠だけを引き直す（購入済みの枠は空のまま）。ラン最初の1回は無料、以後は有料回数 n 回目の価格（10＋5×n×(n−1)÷2）。成功したときだけ回数を進める。
## 行商人でない・商品がない・未購入の枠がない（全枠購入済みは補充を使う）・通貨不足は、何も変えずに理由を返す。成功なら空文字。
func merchant_reroll(pool: RewardPool) -> String:
	var error: String = _require_merchant()
	if error != "":
		return error
	if pool == null:
		return "カード候補の母集団が指定されていません。"
	if shop_offer.is_sold_out():
		return "未購入の枠がありません。補充を使ってください。"
	var price: int = next_reroll_price()
	if gold < price:
		return "所持金が足りません：%d（必要 %d）" % [gold, price]
	gold -= price
	if shop_free_reroll_used:
		shop_paid_rerolls += 1
	else:
		shop_free_reroll_used = true
	_draw_into_open_slots(pool)
	return ""


## 全3枠を購入した後の補充（10）：3枠を引き直す。リロール回数・無料リロール状態は変わらない。
## 行商人でない・商品がない・まだ未購入の枠がある・通貨不足は、何も変えずに理由を返す。成功なら空文字。
func merchant_refill(pool: RewardPool) -> String:
	var error: String = _require_merchant()
	if error != "":
		return error
	if pool == null:
		return "カード候補の母集団が指定されていません。"
	if not shop_offer.is_sold_out():
		return "全枠を購入するまで補充できません。"
	if gold < ShopRules.REFILL_PRICE:
		return "所持金が足りません：%d（必要 %d）" % [gold, ShopRules.REFILL_PRICE]
	gold -= ShopRules.REFILL_PRICE
	shop_offer = ShopOffer.new()
	_draw_into_open_slots(pool)
	return ""


## 今が治癒の泉（M4-SHOP-002）か：治癒の泉のマスに入っている段階。
## 王門の支度場（M4-SHOP-003）の泉の中も含む。
func is_spring() -> bool:
	if phase != RunPhase.EVENT:
		return false
	var kind: int = map.node_at(current).kind
	return kind == MapNodeKind.HEALING_SPRING or (kind == MapNodeKind.KINGS_GATE and gate_facility == GateFacility.SPRING)


## 治癒の泉への入場：無料回復（HP+6、最大40まで）を一度だけ自動で行う。すでに入場済みなら何もしない（二重に回復しない）。
## 実際に回復した量は spring_free_healed に残る（満タンなら0）。治癒の泉でなければ、何も変えずに理由を返す。成功なら空文字。
func begin_spring() -> String:
	if not is_spring():
		return "治癒の泉ではありません。"
	if spring_free_healed >= 0:
		# 王門で泉に入り直した場合：無料回復は最初の利用時だけなので、繰り返さない。
		spring_revisited = true
		return ""
	var before: int = hp
	hp = mini(MAX_HP, hp + SpringRules.FREE_HEAL)
	spring_free_healed = hp - before
	return ""


## 今が王門の支度場（M4-SHOP-003）か：王門のマスに入っている段階（施設の中も含む）。
func is_kings_gate() -> bool:
	return phase == RunPhase.EVENT and map.node_at(current).kind == MapNodeKind.KINGS_GATE


## 今が王門の広間（行商人・泉・編成・王座の間へ進むを選ぶ画面）か：王門の中で、どの施設にも入っていない。
func is_gate_hall() -> bool:
	return is_kings_gate() and gate_facility == GateFacility.NONE


## 王門の広間から施設（行商人か泉）へ入る。商品・購入済み枠・泉の無料回復の記録は王門にいる間保持され、入り直しても引き直さない・繰り返さない。
## 広間でない、施設でない指定は、何も変えずに理由を返す。成功なら空文字。
func enter_gate_facility(facility: int) -> String:
	if not is_gate_hall():
		return "王門の広間ではありません。"
	if facility != GateFacility.MERCHANT and facility != GateFacility.SPRING:
		return "施設ではありません：%d" % facility
	gate_facility = facility
	return ""


## 王門の施設から広間へ戻る（退出の確認はない）。施設の中でなければ、何も変えずに理由を返す。成功なら空文字。
func leave_gate_facility() -> String:
	if not is_kings_gate() or gate_facility == GateFacility.NONE:
		return "王門の施設の中ではありません。"
	gate_facility = GateFacility.NONE
	return ""


## 王門の広間から王座の間へ進み、王戦のマスへ入る（確認は呼び出し側）。以後支度場へは戻れない（マップには戻らず、王戦の開始待ちになる）。
## 広間でない、または王戦のマスへ進めなければ、何も変えずに理由を返す。成功なら空文字。
func advance_to_throne(encounters: EncounterTable) -> String:
	if not is_gate_hall():
		return "王門の広間ではありません。"
	var king: MapNodeId = MapNodeId.new(RunMap.KING_ROW, 0)
	if not map.next_of(current).any(func(n: MapNode) -> bool: return n.id.equals(king)):
		return "王戦のマスへ進めません。"
	var finished: String = finish_event()
	if finished != "":
		return finished
	return move_to(king, encounters)


## 次の有料回復の価格（ラン全体の有料回数から決まる）。
func next_spring_price() -> int:
	return SpringRules.next_paid_heal_price(spring_paid_heals)


## 有料回復（HP+5、最大40まで）。即時にHP・通貨・次の価格が更新される。成功したときだけ回数を進める。
## 治癒の泉でない・入場前・満タン・通貨不足は、何も変えずに理由を返す。成功なら空文字。
func spring_heal() -> String:
	if not is_spring():
		return "治癒の泉ではありません。"
	if spring_free_healed < 0:
		return "治癒の泉にまだ入っていません。"
	if hp >= MAX_HP:
		return "HPが満タンです。"
	var price: int = next_spring_price()
	if gold < price:
		return "所持金が足りません：%d（必要 %d）" % [gold, price]
	gold -= price
	hp = mini(MAX_HP, hp + SpringRules.PAID_HEAL)
	spring_paid_heals += 1
	return ""


## 所持カードの数（デッキ＋控え）。
func card_count() -> int:
	return _deck.size() + _reserve.size()


## 今の所持カードが上限で、獲得するには既存の1枚との交換が要るか。
func needs_exchange() -> bool:
	return card_count() >= RewardRules.MAX_CARDS


## カード獲得イベントで流派（力・護・技）を選び、その流派の通常候補からカード候補を確定する。確定後は流派を変えられない（候補は引き直さない）。
## カード獲得イベントでない、すでに候補が確定している、流派が力・護・技でなければ、何も変えずに理由を返す。成功なら空文字。
func choose_event_style(style: int, pool: RewardPool) -> String:
	if pool == null:
		return "カード候補の母集団が指定されていません。"
	if not is_card_event():
		return "カード獲得イベントではありません。"
	if reward_offer != null:
		return "候補はすでに確定しています。"
	if style != CardStyle.POWER and style != CardStyle.GUARD and style != CardStyle.TECHNIQUE:
		return "流派は力・護・技のいずれかです：%d" % style
	var random := DeterministicRandom.from_state(_random_state)
	var cards: Array[String] = RewardRules.draw_candidates(RewardSource.CARD_EVENT, pool, _owned_ids(), style, random)
	_random_state = random.get_state()
	reward_offer = RewardOffer.new(RewardSource.CARD_EVENT, 0, style, cards)
	return ""


## 提示中の候補から1枚を獲得してマップへ戻る。上限未満は控えへ追加、上限（9枚）では replace_card_id のカード（デッキか控えの既存の1枚）と交換する
## （交換されたカードは同じ位置に新しいカードが入る）。獲得したカードは強化なし。
## 報酬の段階でもカード獲得イベントでもない、候補がない、番号が範囲外、交換の指定が合わない場合は、何も変えずに理由を返す。成功なら空文字。
func claim_reward(index: int, replace_card_id: int = 0) -> String:
	var error: String = _require_offer()
	if error != "":
		return error
	if index < 0 or index >= reward_offer.cards.size():
		return "候補の番号が範囲外です：%d" % index
	var card := RunCard.new(next_card_id, reward_offer.cards[index], false)
	if needs_exchange():
		var slot: Array = _find_card(replace_card_id)
		if slot.is_empty():
			return "交換するカードを指定してください。"
		var holder: Array[RunCard] = slot[0]
		holder[slot[1]] = card
	elif replace_card_id != 0:
		return "上限未満なので交換するカードは指定できません。"
	else:
		_reserve.append(card)
	next_card_id += 1
	reward_offer = null
	phase = RunPhase.MAP
	return ""


## 提示中の候補を獲得せずに見送ってマップへ戻る。カード獲得イベントでは流派を選ぶ前でも見送れる。
## 報酬の段階でもカード獲得イベントでもなければ、何も変えずに理由を返す。成功なら空文字。
func skip_reward() -> String:
	if phase != RunPhase.REWARD and not (phase == RunPhase.EVENT and is_card_event()):
		return "今の段階（%s）ではカードを見送れません。" % RunPhase.to_name(phase)
	reward_offer = null
	phase = RunPhase.MAP
	return ""


## 編成を変える（M4-DECK-001）：個体IDの2枚のカードの位置を入れ替える。同じ領域（デッキ同士・控え同士）なら並べ替え、デッキと控えなら領域をまたぐ交換になる。
## デッキは5枚・控えの枚数・所持カードの組は変わらない（同名の所持上限も変わらない）。強化は個体に付いているので、カードと一緒に動く。
## デッキの順が戦闘の表示順になる（create_hero_setup）。マップを選ぶ段階か王門の広間以外、同じカードを2回指定、所持していないカードは、何も変えずに理由を返す。成功なら空文字。
func swap_cards(first_id: int, second_id: int) -> String:
	if phase != RunPhase.MAP and not is_gate_hall():
		return "編成できる段階ではありません：%s" % RunPhase.to_name(phase)
	if first_id == second_id:
		return "同じカードは入れ替えられません：%d" % first_id
	var first: Array = _find_card(first_id)
	var second: Array = _find_card(second_id)
	if first.is_empty() or second.is_empty():
		return "所持していないカードです：%d、%d" % [first_id, second_id]
	var first_area: Array[RunCard] = first[0]
	var second_area: Array[RunCard] = second[0]
	var held: RunCard = first_area[first[1]]
	first_area[first[1]] = second_area[second[1]]
	second_area[second[1]] = held
	return ""


## ランを自発的に終える（リタイア）。ランが終わっていれば、何も変えずに理由を返す。成功なら空文字。
func retire() -> String:
	var error: String = _require_not_ended()
	if error != "":
		return error
	_end(RunOutcome.RETIRED)
	return ""


## プレイ時間を加える（100ナノ秒単位の刻み）。数え方（開始・停止の時点）は呼び出し側が決める。
## 負の時間、またはランが終わっていれば、何も変えずに理由を返す。成功なら空文字。
func add_play_time(elapsed_ticks: int) -> String:
	if elapsed_ticks < 0:
		return "負の時間は加えられません：%d" % elapsed_ticks
	var error: String = _require_not_ended()
	if error != "":
		return error
	play_time_ticks += elapsed_ticks
	return ""


func _require_offer() -> String:
	if phase != RunPhase.REWARD and not (phase == RunPhase.EVENT and is_card_event()):
		return "今の段階（%s）ではカードを獲得できません。" % RunPhase.to_name(phase)
	if reward_offer == null:
		return "提示中のカード候補がありません。"
	return ""


# 所持カード（デッキ＋控え）の種類ID。
func _owned_ids() -> Array[String]:
	var ids: Array[String] = []
	for card in _deck + _reserve:
		ids.append(card.card)
	return ids


# 個体IDのカードがある領域と位置：[領域（_deck か _reserve）, 位置]。なければ空。
func _find_card(card_id: int) -> Array:
	for i in _deck.size():
		if _deck[i].id == card_id:
			return [_deck, i]
	for i in _reserve.size():
		if _reserve[i].id == card_id:
			return [_reserve, i]
	return []


# 通常戦の敵の候補か。row が1以上ならその行の候補（01は初戦固定の敵）、0ならどこかの区間の候補。
static func _is_normal_candidate(enemy: String, row: int, encounters: EncounterTable) -> bool:
	if row == 1:
		return enemy == encounters.first_enemy
	if row > 1:
		return encounters.normal_candidates(row).has(enemy)
	return enemy == encounters.first_enemy or encounters.early.has(enemy) or encounters.middle.has(enemy) or encounters.late.has(enemy)


func _choose_normal_enemy(row: int, encounters: EncounterTable, random: RandomSource) -> String:
	if row == 1:
		return encounters.first_enemy
	var candidates: Array[String] = []
	for id in encounters.normal_candidates(row):
		if id != last_normal_enemy:
			candidates.append(id)
	return candidates[random.next_below(candidates.size())]


func _end(p_outcome: int) -> void:
	outcome = p_outcome
	phase = RunPhase.ENDED


func _require_phase(required: int) -> String:
	if phase != required:
		return "今の段階（%s）ではこの操作はできません。" % RunPhase.to_name(phase)
	return ""


func _require_mana_workshop() -> String:
	if not is_mana_workshop():
		return "マナ工房ではありません。"
	return ""


func _require_merchant() -> String:
	if not is_merchant():
		return "行商人ではありません。"
	if shop_offer == null:
		return "行商人の商品がまだありません。"
	return ""


# 商品の未購入の枠を、行商人の抽選（保証なし・全流派）で引き直す。候補が足りなければ余る枠は空（未購入のまま）。
func _draw_into_open_slots(pool: RewardPool) -> void:
	var open: Array[int] = shop_offer.open_slots()
	var random := DeterministicRandom.from_state(_random_state)
	var drawn: Array[String] = RewardRules.draw_candidates(RewardSource.MERCHANT, pool, _owned_ids(), hero.style, random, open.size())
	_random_state = random.get_state()
	for i in open.size():
		shop_offer.slots[open[i]] = drawn[i] if i < drawn.size() else ""


func _require_inscription_stage(stage: int) -> String:
	if not is_inscription_workshop():
		return "刻印工房ではありません。"
	if inscription_offer == null:
		return "刻印工房の候補がまだありません。"
	if inscription_offer.stage != stage:
		return "今の段階ではこの操作はできません。"
	return ""


# candidates から excluded を除いて等確率に1個選ぶ。
static func _draw_without(candidates: Array[String], excluded: Array, random: RandomSource) -> String:
	var rest: Array[String] = []
	for id in candidates:
		if not excluded.has(id):
			rest.append(id)
	return rest[random.next_below(rest.size())]


func _finish_workshop() -> void:
	reward_offer = null
	phase = RunPhase.MAP


func _require_not_ended() -> String:
	if phase == RunPhase.ENDED:
		return "ランは終わっています。"
	return ""


# 外へ渡す読み取り専用の写し。内部の配列を書き換えさせない。
static func _read_only(source: Array) -> Array:
	var copy: Array = source.duplicate()
	copy.make_read_only()
	return copy
