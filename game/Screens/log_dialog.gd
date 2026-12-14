class_name LogDialog
extends Modal
## 戦闘ログの一覧（M4-UI-001「戦闘ログ閲覧入口」）。開いた時点の記録を、古い順に出して最新の位置までスクロールする。


## log は戦闘ログ。side_name は陣営（Side）の表示名を返す Callable。on_close は閉じるを押したときに呼ぶ。
static func create(log: Array[BattleLogEntry], side_name: Callable, on_close: Callable) -> LogDialog:
	var dialog := LogDialog.new()
	dialog.build(620)
	dialog.add_centered_label("戦闘ログ", 20, Color("#efe4cb"))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 480)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lines := Widgets.column(3)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for entry in log:
		var line := LogText.format(entry, side_name)
		if line["is_heading"]:
			lines.add_child(Widgets.wrapped_label(line["text"], 13, Palette.GOLD))
		else:
			lines.add_child(Widgets.wrapped_label("　%s" % line["text"], 12, Palette.TEXT))

	scroll.add_child(lines)
	dialog.content.add_child(scroll)

	var close := Widgets.button("閉じる")
	close.custom_minimum_size = Vector2(0, 40)
	close.pressed.connect(on_close)
	dialog.content.add_child(close)

	# 中身の大きさが決まるのは配置の後なので、最新の位置へのスクロールは1フレーム遅らせる。
	scroll.ready.connect(_scroll_to_end.bind(scroll), CONNECT_DEFERRED)
	return dialog


static func _scroll_to_end(scroll: ScrollContainer) -> void:
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
