class_name DevPanel
extends PanelContainer
## 開発用パネル：乱数の種と、両陣営の待機効果（キー・期限）、ターン内の履歴（支払ったマナのID）、使えるマナ・プールのID、袋の残り数、当ターン抽選分。
## 本画面の敵マナ欄（EnemyManaPanel）より詳しく、敵側のマナもIDで見られる。表示だけで入力は受けない。
## 作るかどうかは戦闘画面が開発ビルドか（OS.is_debug_build）で決める。

var _lines: VBoxContainer = null


static func create() -> DevPanel:
	var panel := DevPanel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 100
	panel.add_theme_stylebox_override("panel", Widgets.box(Color("#05080ee6"), Color("#4a7a5a"), 1, 6, 8))
	Widgets.place(panel, 8, 96, 340, 0)
	panel._lines = Widgets.column(1)
	panel._lines.custom_minimum_size = Vector2(324, 0)
	panel.add_child(panel._lines)
	return panel


## side_name は陣営（Side）の表示名を返す Callable。
func refresh(session: BattleSession, side_name: Callable) -> void:
	Widgets.clear_children(_lines)
	var battle := session.battle
	_add("開発用（F3で切り替え）　乱数の種 %d" % session.seed_value, Palette.HERO_HP)
	var winner_text: String = "　勝者 %s" % side_name.call(battle.winner) if battle.winner != null else ""
	_add("手番 %s　ターン %d%s" % [side_name.call(battle.active_side), session.turn, winner_text], Palette.MUTED)
	for side in [Side.HERO, Side.ENEMY]:
		_add_side(session, side, side_name.call(side))

	# 中身に合わせて高さを縮める。
	size = Vector2(size.x, 0)


func _add_side(session: BattleSession, side: int, side_label: String) -> void:
	var combatant := session.battle.get_combatant(side)
	_add("■ %s　HP %d　バリア %d" % [side_label, combatant.hp, combatant.barrier], Palette.GOLD)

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


func _add(text: String, color: Color = Palette.TEXT) -> void:
	_lines.add_child(Widgets.wrapped_label(text, 11, color))
