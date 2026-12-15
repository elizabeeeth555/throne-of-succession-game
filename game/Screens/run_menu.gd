class_name RunMenu
extends Modal
## ラン中メニュー（M4-RUN-004）：「ゲームに戻る」「設定」「中断してタイトルへ」「リタイア」。
## 中断は最後の保存地点から再開する旨を、リタイアは再開できなくなる旨を、それぞれ確認してから呼ぶ。設定の中身はまだないので項目だけ置く。

var _on_resume: Callable = Callable()
var _on_suspend: Callable = Callable()
var _on_retire: Callable = Callable()
var _resolved: bool = false


## on_resume は「ゲームに戻る」を押したときに呼ぶ（メニューを閉じるのは呼び出し側）。
## on_suspend は中断を、on_retire はリタイアを確定したときに1回だけ呼ぶ。
static func create(on_resume: Callable, on_suspend: Callable, on_retire: Callable) -> RunMenu:
	var menu := RunMenu.new()
	menu._on_resume = on_resume
	menu._on_suspend = on_suspend
	menu._on_retire = on_retire
	menu.build(360)
	menu._show_main()
	return menu


## メニューを経ずに、リタイアの確認だけを出す（戦闘の敵エラー時の「ランをやめる」など、実質リタイアになる経路用）。
## 確認の文言と挙動はメニューのリタイアと同じ。on_cancel は「やめる」を押したときに呼ぶ（確認を閉じるのは呼び出し側）。
static func create_retire_confirm(on_cancel: Callable, on_retire: Callable) -> RunMenu:
	var menu := RunMenu.new()
	menu._on_retire = on_retire
	menu.build(360)
	menu._show_retire_confirm(on_cancel)
	return menu


func _show_main() -> void:
	Widgets.clear_children(content)
	add_centered_label("メニュー", 22, Palette.GOLD)
	_add_item("ゲームに戻る", true, _resolve.bind(_on_resume))
	var settings := _add_item("設定（準備中）", false, func() -> void: pass)
	settings.disabled = true
	_add_item("中断してタイトルへ", false, _show_confirm.bind(
		"中断してタイトルへ",
		"最後の自動保存の地点（ラン開始直後・戦闘開始前・マップに戻ったとき）から再開します。戦闘中・報酬選択中・イベント中の進行は保存されません。",
		"中断する",
		_on_suspend,
		Callable()))
	_add_item("リタイア", false, _show_retire_confirm.bind(_show_main))


func _show_retire_confirm(back: Callable) -> void:
	_show_confirm(
		"リタイア",
		"このランを終えて結果画面へ進みます。リタイアすると、このランは再開できなくなります。",
		"リタイアする",
		_on_retire,
		back)


## back は「やめる」を押したときに呼ぶ（空ならメニューの一覧へ戻る）。
func _show_confirm(title: String, message: String, confirm_text: String, action: Callable, back: Callable) -> void:
	if back.is_null():
		back = _show_main
	Widgets.clear_children(content)
	add_centered_label(title, 22, Palette.GOLD)
	add_centered_label(message, 14, Palette.TEXT)
	var buttons := add_actions("やめる", confirm_text)
	var cancel: Button = buttons["cancel"]
	var confirm: Button = buttons["confirm"]
	cancel.pressed.connect(func() -> void: back.call_deferred())
	confirm.pressed.connect(func() -> void:
		cancel.disabled = true
		confirm.disabled = true
		_resolve(action))


func _add_item(text: String, primary: bool, action: Callable) -> Button:
	var button := Widgets.button(text, primary)
	button.custom_minimum_size = Vector2(0, 40)
	# 中身の差し替えは押されたボタンの処理が終わってから行う（押されたボタンを、その処理中に解放しない）。
	button.pressed.connect(func() -> void: action.call_deferred())
	content.add_child(button)
	return button


## メニューを抜ける通知を1回だけ行う。
func _resolve(action: Callable) -> void:
	if _resolved:
		return

	_resolved = true
	action.call()
