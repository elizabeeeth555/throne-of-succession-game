class_name PlayableText
extends RefCounted
## カード・固有行動の表示用の短い文。文は手書きせず効果のパラメータから作るので、数値を直せば表示もそろう。

const _SLOT_NAMES: Dictionary = {
	CostSlot.RED: "赤",
	CostSlot.BLUE: "青",
	CostSlot.YELLOW: "黄",
	CostSlot.ANY: "任意",
}
## branch_lines の並びの色（赤・青・黄）。
const BRANCH_COLORS: Array[int] = [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]


## 表示名。カードはカードの名前（強化済みなら記号付き）。固有行動は名前を持たないので「赤1：6ダメージ」の形。
## 文を作れない使えるものなら push_error して空文字。
static func name_of(playable: Playable) -> String:
	if playable is CardInstance:
		return (playable as CardInstance).name
	if playable is EnemyAction:
		var text: String = describe(playable)
		return "" if text == "" else "%s：%s" % [cost_text(playable.cost), text]
	push_error("この使えるものの表示名は作れません。")
	return ""


## 効果の短い文（強化済みなら強化後の数値）。文を作れない効果なら push_error して空文字。
## detailed なら、立てているキーワードの説明を添えた詳細の文（カード使用の画面。シミュレーション専用カードだけ違う）。
static func describe(playable: Playable, detailed: bool = false) -> String:
	var upgraded: bool = playable.is_upgraded
	var effect: CardEffect = playable.effect
	if effect is SimCardEffect:
		var sim := effect as SimCardEffect
		return sim.detail_text() if detailed else sim.text
	if effect is FixedEffect:
		var fixed := effect as FixedEffect
		return _values(fixed.damage.get_value(upgraded), fixed.barrier.get_value(upgraded), 0)
	if effect is PoolBreakEffect:
		return "%dダメージ＋プール1個破壊" % (effect as PoolBreakEffect).damage
	if effect is BellChimeEffect:
		return "%dダメージ＋蓄力1" % (effect as BellChimeEffect).damage
	if effect is BellStrikeEffect:
		var strike := effect as BellStrikeEffect
		return "%d＋蓄力×%dダメージ。解決後に蓄力0" % [strike.base_damage, strike.damage_per_charge]
	if effect is NextCardBonusEffect:
		return "次のカードのダメージ・バリア+%d" % (effect as NextCardBonusEffect).bonus.get_value(upgraded)
	if effect is AmplifyEffect:
		return "次のダメージを%s倍（切り捨て）。次の自ターン終了まで" % _multiplier((effect as AmplifyEffect).multiplier_percent.get_value(upgraded))
	if effect is ParryEffect:
		return "バリア%d。次の敵ターンに直接攻撃を吸収したら、次の自ターンに1個追加で引く" % (effect as ParryEffect).barrier.get_value(upgraded)
	if effect is BranchArtEffect:
		var branch := effect as BranchArtEffect
		return "任意枠が赤：%s／青：%s／黄：%s" % [_branch(branch.red, upgraded), _branch(branch.blue, upgraded), _branch(branch.yellow, upgraded)]
	if effect is ChainBladeEffect:
		var chain := effect as ChainBladeEffect
		return "%dダメージ。この自ターンに別のカードが敵のHPかバリアを削っていれば%dダメージ" % [chain.damage.get_value(upgraded), chain.boosted_damage.get_value(upgraded)]
	if effect is FinisherEffect:
		var finisher := effect as FinisherEffect
		return "%d＋使用前に使った別のカード1枚につき%dダメージ" % [finisher.base.get_value(upgraded), finisher.per_card]
	if effect is IgniteEffect:
		return "%dダメージ。次のカードで支払った赤1個を選んで返却（自ターン終了まで）" % (effect as IgniteEffect).damage.get_value(upgraded)
	if effect is InterceptEffect:
		var intercept := effect as InterceptEffect
		return "バリア%d。次の敵ターンに直接攻撃を吸収した分を、敵のバリアを無視して反撃（累計%dまで）" % [intercept.barrier.get_value(upgraded), intercept.counter_cap.get_value(upgraded)]
	if effect is BarrierReleaseEffect:
		return "使用直前の全バリアを消費し、%d＋消費した量のダメージ" % (effect as BarrierReleaseEffect).damage.get_value(upgraded)
	if effect is BarrierExtendEffect:
		return "バリア%d。次の敵ターン終了時の残りバリアを、次の自ターンへ持ち越す" % (effect as BarrierExtendEffect).barrier.get_value(upgraded)
	if effect is ShieldBashEffect:
		var bash := effect as ShieldBashEffect
		return "%d＋現在のバリアの半分のダメージ（合計%dまで。バリアは消費しない）" % [bash.damage.get_value(upgraded), bash.cap.get_value(upgraded)]
	if effect is ZanshinEffect:
		var extra: int = (effect as ZanshinEffect).extra.get_value(upgraded)
		return "迎撃の待機中だけ使える。次の敵ターン終了時の迎撃の残り反撃量%sを、次の自ターンの最初の正の直接ダメージに加算" % ("＋%d" % extra if extra > 0 else "")
	if effect is DepriveEffect:
		var deprive := effect as DepriveEffect
		return "%dダメージ。敵のマナプールの1個を選んで破壊（空ならバリア%d）" % [deprive.damage.get_value(upgraded), deprive.fallback_barrier]
	if effect is TenjinEffect:
		var tenjin := effect as TenjinEffect
		var table := PackedStringArray()
		for value in tenjin.damages:
			table.append(str(value))
		return "任意のマナを追加で支払える。追加0〜%d個で%sダメージ、以降は1個につき＋%d。追加%d個以上なら、削った敵バリアの%d%%をHPへの追加ダメージ" % [
			tenjin.damages.size() - 1, "／".join(table), tenjin.per_extra_beyond, tenjin.conversion_threshold, tenjin.conversion_percent.get_value(upgraded)]
	if effect is WarfireEffect:
		var warfire := effect as WarfireEffect
		var growth: int = warfire.growth.get_value(upgraded)
		var text: String = "自ターン中、以後の攻撃カードの直接ダメージ＋%d" % warfire.bonus
		return text + ("（攻撃カードを使うごとに加算＋%d）" % growth if growth > 0 else "")
	if effect is MirrorRealmEffect:
		var cap: int = (effect as MirrorRealmEffect).cap.get_value(upgraded)
		return "次の敵ターンの最初の直接攻撃を完全に無効にし、その量（%s）を次の自ターンの最初の攻撃カードのダメージに加算" % ("上限なし" if cap < 0 else "最大%d" % cap)
	if effect is GuardianOathEffect:
		var oath := effect as GuardianOathEffect
		var oath_text: String = "バリア%d。自ターン中、以後に別のカードを使うごとにバリア%d" % [oath.barrier, oath.per_play_barrier]
		return oath_text + ("。自ターン終了時の現バリアの半分を通常ダメージ" if oath.converts_at_turn_end.get_value(upgraded) else "")
	if effect is BombardEffect:
		return "敵の現在の袋の、爆弾でない1個を爆弾にする（爆弾は2個まで）。爆弾は抽選枠を1つ消費して爆発し、%dダメージ（バリアが先に軽減）" % (BagToken.STRONG_BOMB_DAMAGE if upgraded else BagToken.BOMB_DAMAGE)
	if effect is ReorganizeEffect:
		return "自分の袋から%d個をランダムに提示。1個を選んで赤・青・黄の1色に変える（この戦闘の補充にも反映）" % (effect as ReorganizeEffect).candidate_count.get_value(upgraded)
	if effect is TuneEffect:
		var tune_text: String = "使わない未使用のマナ1個を別の色に変え、袋から1個を即時に引く"
		return tune_text + ("。引く前に赤・青・黄・白から色を指定する" if (effect as TuneEffect).chooses_draw_color.get_value(upgraded) else "")
	if effect is ThreeColorsEffect:
		return "この自ターンに赤・青・黄をすべて払った後だけ使える。%dダメージ。自分の袋の通常色1個を白にする%s" % [
			(effect as ThreeColorsEffect).damage.get_value(upgraded), "（この戦闘の補充でも白のまま）" if upgraded else "（次の補充で解除）"]
	push_error("この効果の文は作れません。")
	return ""


## 手札にあるときの、今の状態での効果の数値の一言（色数条件の計算撃・三原色の「現在：10ダメージ」。M4-SIM-002）。ないカードは空。
static func current_note(playable: Playable, user: Combatant) -> String:
	if playable.effect is SimCardEffect:
		return (playable.effect as SimCardEffect).current_note(user)
	return ""


## 印字コストの文。すべて同じ色なら「赤2」、混ざっていれば印字の順に「黄＋任意」。
static func cost_text(cost: Array[int]) -> String:
	if cost.is_empty():
		return "なし"
	var distinct: Dictionary = {}
	for slot in cost:
		distinct[slot] = true
	if distinct.size() == 1:
		return "%s%d" % [_SLOT_NAMES[cost[0]], cost.size()]
	var names: PackedStringArray = []
	for slot in cost:
		names.append(_SLOT_NAMES[slot])
	return "＋".join(names)


## 百分率の倍率を「1.5」の形にする（小数は最大2桁、末尾の0は書かない）。
static func _multiplier(percent: int) -> String:
	var whole: int = percent / 100
	var fraction: int = percent % 100
	if fraction == 0:
		return str(whole)
	var digits: String = "%02d" % fraction
	if digits.ends_with("0"):
		digits = digits.substr(0, 1)
	return "%d.%s" % [whole, digits]


## 分岐術の枝ごとの文（赤・青・黄の順。例：「任意枠が赤：9ダメージ」）。カードの詳細で、払う色に対応する枝を強調するのに使う。
## 分岐術でなければ空。
static func branch_lines(playable: Playable) -> Array[String]:
	var lines: Array[String] = []
	if not (playable.effect is BranchArtEffect):
		return lines
	var branch := playable.effect as BranchArtEffect
	var upgraded: bool = playable.is_upgraded
	lines.append("任意枠が赤：%s" % _branch(branch.red, upgraded))
	lines.append("任意枠が青：%s" % _branch(branch.blue, upgraded))
	lines.append("任意枠が黄：%s" % _branch(branch.yellow, upgraded))
	return lines


static func _branch(outcome: BranchOutcome, upgraded: bool) -> String:
	return _values(outcome.damage.get_value(upgraded), outcome.barrier.get_value(upgraded), outcome.extra_draw)


## 0の値は書かない（効果も0の値は適用しない）。
static func _values(damage: int, barrier: int, extra_draw: int) -> String:
	var parts: PackedStringArray = []
	if damage > 0:
		parts.append("%dダメージ" % damage)
	if barrier > 0:
		parts.append("バリア%d" % barrier)
	if extra_draw > 0:
		parts.append("%d個引く" % extra_draw)
	return "＋".join(parts)
