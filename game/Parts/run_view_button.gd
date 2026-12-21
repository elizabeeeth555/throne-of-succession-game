class_name RunViewButton
extends Button
## 「所持品」ボタン（M4-UI-002）：独立イベント画面から、デッキ・控え・恒久袋・刻印・ステータスの閲覧モーダル（DeckDialog の閲覧専用）を開く。
## 閲覧専用で、閉じても画面の状態・選択は何も変わらない。見た目と配置は RunViewButton.tscn と置き先の画面の .tscn、ここは開閉だけ。

var _run: RunState = null
var _host: Control = null
var _dialog: DeckDialog = null


## run は閲覧するラン、host はモーダルを重ねる先（画面の DialogLayer、なければ画面そのもの）。
func setup(run: RunState, host: Control) -> void:
	_run = run
	_host = host


func _ready() -> void:
	pressed.connect(open)


## モーダルが開いているか。
func is_open() -> bool:
	return _dialog != null


## 開いているモーダル（なければ null）。
func dialog() -> DeckDialog:
	return _dialog


func open() -> void:
	if _dialog != null or _run == null or _host == null:
		return
	_dialog = DeckDialog.create_view(_run)
	_dialog.closed.connect(close)
	_host.add_child(_dialog)


func close() -> void:
	if _dialog == null:
		return
	_host.remove_child(_dialog)
	_dialog.queue_free()
	_dialog = null
