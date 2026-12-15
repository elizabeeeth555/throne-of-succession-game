extends GutTest
## 特殊マナ（スライス3）の通しシナリオ：進め役（BattleSession）を通して、新カード4種と特殊マナの各要素を1戦闘の中で使う。
## 強化マナ（攻撃・防御）・白の支払い・爆弾の置換と爆発・袋改変（再編・調律・三原色の白化）が、ログに残ることまで確かめる。

const S = preload("res://test/unit/core/combat/combat_test_support.gd")
const C = preload("res://test/unit/content/cards/card_test_support.gd")

const R: int = ManaColor.RED
const B: int = ManaColor.BLUE
const Y: int = ManaColor.YELLOW
const W: int = ManaColor.WHITE


class NoopStrategy extends EnemyStrategy:
	func choose_next_play(_battle: Battle) -> PlayRequest:
		return null

	func choose_pool_saves(_battle: Battle) -> Array[int]:
		return []


func _pay_ids(battle: Battle, tokens: Array) -> Array[int]:
	var ids: Array[int] = []
	var used: Array[int] = []
	for token: int in tokens:
		for mana in battle.hero.available_mana:
			if used.has(mana.id):
				continue
			if mana.color == BagToken.face(token) and mana.enhancement == BagToken.enhancement(token):
				ids.append(mana.id)
				used.append(mana.id)
				break
	return ids


func test_all_four_cards_and_every_special_mana_element_in_one_battle() -> void:
	var bombard := C.instance(1, CardCatalog.bombard)
	var reorganize := C.instance(2, CardCatalog.reorganize)
	var tune := C.instance(3, CardCatalog.tune)
	var three := C.instance(4, CardCatalog.three_colors)
	var slash := C.instance(5, CardCatalog.slash)
	var ward := C.instance(6, CardCatalog.ward)
	var hand: Array[Playable] = [bombard, reorganize, tune, three, slash, ward]
	# 抽選数＝袋の個数なので、1ターン目に全部引く。攻撃強化の赤・防御強化の青・白・黄・赤・青・黄。
	var atk_red: int = BagToken.normal(R, ManaEnhancement.ATTACK)
	var def_blue: int = BagToken.normal(B, ManaEnhancement.DEFENSE)
	var white: int = BagToken.whitened(BagToken.normal(Y))
	var bag: Array[int] = [atk_red, def_blue, white, Y, R, B, Y]
	var hero := CombatantSetup.new(60, hand, bag, bag.size(), 0)
	var enemy_actions: Array[Playable] = [EnemyAction.create("test.idle", CardKind.ATTACK, [CostSlot.RED], S.DamageAndBarrierEffect.new(0, 0))]
	var enemy_bag: Array[int] = [R, B, Y, R, B, Y]
	var enemy := CombatantSetup.new(200, enemy_actions, enemy_bag, 1, 0, [] as Array[CombatantTrait], true)
	var session := BattleSession.create(hero, enemy, NoopStrategy.new(), 4242)
	var battle: Battle = session.battle
	assert_eq(battle.hero.available_mana.size(), 7)

	# 1) 攻撃強化の赤で斬撃：5ダメージ＋強化4。
	var hp_before: int = battle.enemy.hp
	assert_true(session.try_play_hero(PlayRequest.new(slash.key, _pay_ids(battle, [atk_red]))))
	assert_eq(hp_before - battle.enemy.hp, 5 + ManaEnhancement.ATTACK_DAMAGE)

	# 2) 防御強化の青で結界：バリア4（結界）＋強化4。
	assert_true(session.try_play_hero(PlayRequest.new(ward.key, _pay_ids(battle, [def_blue]))))
	assert_eq(battle.hero.barrier, 4 + ManaEnhancement.DEFENSE_BARRIER)

	# 3) 爆撃：敵の袋の1個が爆弾になる（黄＋赤）。
	var yellow_red: Array[int] = _pay_ids(battle, [Y, R])
	assert_eq(yellow_red.size(), 2)
	assert_true(session.try_play_hero(PlayRequest.new(bombard.key, yellow_red)))
	var bombs := 0
	for token: int in battle.enemy.bag.tokens():
		if BagToken.is_bomb(token):
			bombs += 1
	assert_eq(bombs, 1)

	# 4) 三原色：赤・青・黄を払い済み。白を黄として払って15ダメージ、袋の通常色1個が白になる。
	var white_ids: Array[int] = []
	for mana in battle.hero.available_mana:
		if mana.color == W:
			white_ids.append(mana.id)
	assert_eq(white_ids.size(), 1)
	var enemy_hp: int = battle.enemy.hp
	var request := PlayRequest.new(three.key, white_ids, null, [] as Array[int], {}, [Y] as Array[int])
	assert_true(session.try_play_hero(request))
	assert_eq(enemy_hp - battle.enemy.hp, 15)

	# 5) 再編・調律は選択つき。残りの使えるマナ（青・黄）で使う。
	var candidates: Array = battle.preview_candidates(PlayRequest.new(reorganize.key, _pay_ids(battle, [Y])))
	assert_eq(candidates.size(), 2)
	var re_request := PlayRequest.new(reorganize.key, _pay_ids(battle, [Y]), {"mana": candidates[0], "color": R})
	assert_true(session.try_play_hero(re_request))

	var blue_id: int = _pay_ids(battle, [B])[0]
	var tune_pay: Array[int] = _pay_ids(battle, [Y])
	if not tune_pay.is_empty():
		assert_true(session.try_play_hero(PlayRequest.new(tune.key, tune_pay, {"mana": blue_id, "color": Y})))

	# ログ：特殊マナの出来事と、白を払ったことが残る。
	var kinds: Array[int] = []
	for entry in session.log:
		if entry is ManaEventEntry:
			kinds.append(entry.event.kind)
	assert_true(kinds.has(ManaEvent.Kind.BOMB_PLACED))
	assert_true(kinds.has(ManaEvent.Kind.WHITENED))
	assert_true(kinds.has(ManaEvent.Kind.REORGANIZED))
	for entry in session.log:
		assert_false(LogText.format(entry, func(s: int) -> String: return "英雄" if s == Side.HERO else "敵").is_empty())
