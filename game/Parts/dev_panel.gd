class_name DevPanel
extends PanelContainer
## 開発用パネル：乱数の種と、両陣営の待機効果（キー・期限）、ターン内の履歴（支払ったマナのID）、使えるマナ・プールのID、袋の残り数、当ターン抽選分。
## 本画面の敵マナ欄（EnemyManaPanel）より詳しく、敵側のマナもIDで見られる。表示だけで入力は受けない。
## 戦闘画面のシーンに置き、開発ビルドか（OS.is_debug_build）でなければ戦闘画面が取り除く。行のラベルは使い回す。

const _LINE_SCENE_PATH: String = "res://Parts/DevPanelLine.tscn"

## 行の種類ごとの Theme の型バリエーション。
const _VARIATIONS: Dictionary = {
	"text": &"BattleDevLabel",
	"head": &"BattleDevHeadLabel",
	"muted": &"BattleDevMutedLabel",
	"gold": &"BattleDevGoldLabel",
}

var _line_labels: Array[Label] = []
var _line_count: int = 0

@onready var _lines: VBoxContainer = %Lines


## side_name は陣営（Side）の表示名を返す Callable。行のラベルは使い回し、足りない分だけ増やす。
func refresh(session: BattleSession, side_name: Callable) -> void:
	_line_count = 0
	var battle := session.battle
	_add("開発用（F3で切り替え）　乱数の種 %d" % session.seed_value, "head")
	var winner_text: String = "　勝者 %s" % side_name.call(battle.winner) if battle.winner != null else ""
	_add("手番 %s　ターン %d%s" % [side_name.call(battle.active_side), session.turn, winner_text], "muted")
	for side in [Side.HERO, Side.ENEMY]:
		_add_side(session, side, side_name.call(side))

	# 使わなかった行を隠し、中身に合わせて高さを縮める。
	for i in _line_labels.size():
		_line_labels[i].visible = i < _line_count
	size = Vector2(size.x, 0)


func _add_side(session: BattleSession, side: int, side_label: String) -> void:
	var combatant := session.battle.get_combatant(side)
	_add("■ %s　HP %d　バリア %d" % [side_label, combatant.hp, combatant.barrier], "gold")

	var bag := combatant.bag
	var colors := PackedStringArray()
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		if bag.refill_composition.has(color):
			colors.append("%s%d" % [GameText.color(color), bag.count_of(color)])
	_add("袋 残り%d（%s）" % [bag.remaining_count(), " ".join(colors)])

	# 当ターンの抽選は手番の側だけ。手番でない側の最後の記録は前ターンの抽選なので出さない。
	if side == session.battle.active_side:
		var drawn: Array[Mana] = []
		var started := EnemyManaPanel.last_turn_started(session, side)
		if started != null:
			drawn = started.drawn
		_add("当ターン抽選 %s" % _ids(drawn))
	else:
		_add("当ターン抽選 —")

	_add("使えるマナ %s" % _ids(combatant.available_mana))
	_add("プール %s（上限%d）" % [_ids(combatant.pool), combatant.max_pool_size])

	if combatant.pending_effects.is_empty():
		_add("待機効果 なし")

	for effect in combatant.pending_effects:
		_add("待機効果 %s「%s」期限：%s" % [effect.key(), PendingEffectText.describe(effect), GameText.expiry(effect.expiry())])

	var record := combatant.turn_record
	_add("ターン内の履歴（得たバリア %d）" % record.barrier_gained)
	for play in record.plays:
		_add("　%s ← %s" % [PlayableText.name_of(play.used), _ids(play.paid)])


static func _ids(mana: Array[Mana]) -> String:
	var names := PackedStringArray()
	for value in mana:
		names.append(GameText.mana_with_id(value))
	return " ".join(names) if not names.is_empty() else "なし"


func _add(text: String, kind: String = "text") -> void:
	if _line_count == _line_labels.size():
		var line := (load(_LINE_SCENE_PATH) as PackedScene).instantiate() as Label
		_lines.add_child(line)
		_line_labels.append(line)

	var label := _line_labels[_line_count]
	label.text = text
	label.theme_type_variation = _VARIATIONS[kind]
	_line_count += 1
