class_name TitleScreen
extends Control
## タイトル（M4-RUN-001）：「新しいランを始める」「続きから」「設定」。見た目と配置は TitleScreen.tscn、ここは状態の反映と入力だけ。
## 「続きから」は再開できる中断データがあるときだけ押せる（M4-RUN-004）。保存データがあるのに新しいランを始めるときは、破棄の確認を経る。
## 設定の中身はまだないので項目だけ置く。
## 「戦闘シミュレーション」（M4-SIM-001）は、ランを始めず保存データにも触れずに戦闘へ進む（破棄の確認は要らない）。

const SCENE_PATH: String = "res://Screens/TitleScreen.tscn"


## 保存データがあるときの「続きから」の表示。
class ContinueOption:
	## ボタンの下に出す文（再開できるときは中断したランの概要、できないときは理由）。
	var note: String
	## 「続きから」を押したときに呼ぶ。再開できないときは空の Callable で、ボタンを押せなくする。
	var on_continue: Callable

	func _init(p_note: String, p_on_continue: Callable = Callable()) -> void:
		note = p_note
		on_continue = p_on_continue

	func can_continue() -> bool:
		return not on_continue.is_null()


var _on_new_run: Callable = Callable()
var _on_simulation: Callable = Callable()
var _continue: ContinueOption = null
var _acted: bool = false

@onready var _new_run_button: Button = %NewRunButton
@onready var _resume_button: Button = %ResumeButton
@onready var _resume_note_label: Label = %ResumeNoteLabel
@onready var _simulation_button: Button = %SimulationButton


## on_new_run は新しいランを始めるとき（保存データがあれば破棄の確認の後）に1回だけ呼ぶ。
## continue_option は保存データの「続きから」の表示。保存データがなければ null で、「続きから」は押せない。
## on_simulation は「戦闘シミュレーション」を押したときに1回だけ呼ぶ（省略すればボタンは押せない）。
static func create(on_new_run: Callable, continue_option: ContinueOption, on_simulation: Callable = Callable()) -> TitleScreen:
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as TitleScreen
	screen._on_new_run = on_new_run
	screen._continue = continue_option
	screen._on_simulation = on_simulation
	return screen


func _ready() -> void:
	_resume_button.disabled = _continue == null or not _continue.can_continue()
	if _continue != null:
		_resume_note_label.text = _continue.note
		# 再開できない理由は、色を変えて目立たせる（見た目はTheme側の型バリエーション）。
		_resume_note_label.theme_type_variation = &"NoteLabel" if _continue.can_continue() else &"ErrorNoteLabel"

	_simulation_button.disabled = _on_simulation.is_null()
	_simulation_button.pressed.connect(_on_simulation_pressed)
	_new_run_button.pressed.connect(_on_new_run_pressed)
	_resume_button.pressed.connect(_on_resume_pressed)


func _on_resume_pressed() -> void:
	if _continue != null and _continue.can_continue():
		_act(_continue.on_continue)


func _on_simulation_pressed() -> void:
	if not _on_simulation.is_null():
		_act(_on_simulation)


func _on_new_run_pressed() -> void:
	if _acted:
		return

	# 保存データ（再開できないものも含む）は新しいランの開始で上書きされるので、どれも破棄の確認を経る。
	if _continue == null:
		_act(_on_new_run)
	else:
		# 確認の表示は押されたボタンの処理が終わってから行う。
		_show_discard_confirm.call_deferred()


## 既存のランの保存データを破棄して新しいランを始めるかの確認。
func _show_discard_confirm() -> void:
	var message: String = "保存データは、新しいランを始めると上書きされます。" if not _continue.can_continue() \
		else "中断したランは、新しいランを始めると破棄され、続きから再開できなくなります。"
	var dialog := DiscardConfirmDialog.create(message)
	dialog.confirmed.connect(_act.bind(_on_new_run))
	add_child(dialog)


## 画面を抜ける通知。二重に押されても、ほかのボタンと合わせて1回だけ呼ぶ。
func _act(action: Callable) -> void:
	if _acted:
		return

	_acted = true
	_new_run_button.disabled = true
	_resume_button.disabled = true
	_simulation_button.disabled = true
	action.call()
