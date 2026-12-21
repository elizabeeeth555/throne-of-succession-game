class_name DeckDialog
extends Control
## 編成モーダル（M4-DECK-001）：戦闘デッキ（編成順）と控えを区別して並べ、カードを2回順に選んで位置を入れ替える。袋と刻印は閲覧のみ。
## 1回目の選択は金枠、同じカードの再クリックで解除。2回目に別のカードを選ぶと入れ替えが成立し、すぐ反映される（保存ボタンはなく、保存は呼び出し側）。
## 閉じるときは未確定の選択だけを解除する（編成は変えない）。見た目と配置は DeckDialog.tscn、ここは状態の反映と入力だけ。
## カードの部品は個体IDで使い回し、入れ替えでは作り直さずに並べ直す。

## 閉じるが押された。閉じるのは呼び出し側。
signal closed

const SCENE_PATH: String = "res://Dialogs/DeckDialog.tscn"

var _run: RunState = null
var _swap: Callable = Callable()
## 閲覧専用（イベント画面から開くとき）。カードを押せず、入れ替えもしない。
var _view_only: bool = false
## 1回目に選んだカードの個体ID。未選択は 0。
var _selected_id: int = 0
## 個体ID → RewardCardButton
var _buttons: Dictionary = {}

@onready var _title_label: Label = %TitleLabel
@onready var _view_only_header_label: Label = %ViewOnlyHeaderLabel
@onready var _inscription_detail_label: Label = %InscriptionDetailLabel
@onready var _message_label: Label = %MessageLabel
@onready var _deck_header_label: Label = %DeckHeaderLabel
@onready var _deck_row: HBoxContainer = %DeckRow
@onready var _reserve_header_label: Label = %ReserveHeaderLabel
@onready var _reserve_row: HBoxContainer = %ReserveRow
@onready var _bag_label: Label = %BagLabel
@onready var _inscription_label: Label = %InscriptionLabel
@onready var _close_button: Button = %CloseButton


## run は編成するラン。swap は2枚の個体ID（first_id, second_id）を受け取って入れ替え、失敗の理由（成功なら空文字）を返す関数。
static func create(run: RunState, swap: Callable) -> DeckDialog:
	var dialog := (load(SCENE_PATH) as PackedScene).instantiate() as DeckDialog
	dialog._run = run
	dialog._swap = swap
	return dialog


## 閲覧専用のモーダル（M4-UI-002）。独立イベント画面から開き、デッキ・控え・恒久袋・刻印・ステータスを見るだけ。編成は変えられない。
## 閉じても呼び出し側の画面は何も変わらない（開く前の選択状態のまま）。
static func create_view(run: RunState) -> DeckDialog:
	var dialog := create(run, Callable())
	dialog._view_only = true
	return dialog


## 閲覧専用か。
func is_view_only() -> bool:
	return _view_only


func _ready() -> void:
	_inscription_detail_label.visible = _view_only
	if _view_only:
		# 縦に収めるため、閲覧専用では見出しと刻印の1行を省き、刻印は名前・条件・効果の詳細にまとめる。
		_title_label.text = "所持品の確認（閲覧のみ）"
		_view_only_header_label.hide()
		_inscription_label.hide()
	_close_button.pressed.connect(closed.emit)
	_show_view_only()
	_refresh()


## 選択中（1回目）のカードの個体ID。未選択は 0。
func selected_id() -> int:
	return _selected_id


## カードのボタンを個体IDで引く（なければ null）。
func button_of(card_id: int) -> RewardCardButton:
	return _buttons.get(card_id)


func _show_view_only() -> void:
	var bag := PackedStringArray()
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		var count: int = _run.bag.filter(func(m: PermanentMana) -> bool: return m.color == color).size()
		if count > 0:
			bag.append("%s%d" % [GameText.color(color), count])
	var enhanced: int = _run.bag.filter(func(m: PermanentMana) -> bool: return m.enhancement != ManaEnhancement.NONE).size()
	_bag_label.text = "恒久袋　%d個　%s" % [_run.bag.size(), "・".join(bag)]
	if enhanced > 0:
		_bag_label.text += "　（強化マナ %d個）" % enhanced
	_inscription_label.text = "刻印　%s" % InscriptionText.describe(_run.inscription)
	_inscription_detail_label.text = "刻印　%s\n%s" % [InscriptionText.describe(_run.inscription), InscriptionText.detail(_run.inscription)]


## ランの今の編成に合わせて、見出し・カードの並び・選択の見た目を更新する（部品は作り直さない）。
func _refresh() -> void:
	_deck_header_label.text = "戦闘デッキ %d枚（編成順・戦闘の表示順）" % _run.deck.size()
	_reserve_header_label.text = "控え %d / %d枚" % [_run.reserve.size(), RewardRules.MAX_CARDS - StarterKit.DECK_SIZE]
	_sync_row(_deck_row, _run.deck)
	_sync_row(_reserve_row, _run.reserve)
	if _view_only:
		_message_label.text = "HP %d / %d　　所持金 %d　　（編成はマップで行えます）" % [_run.hp, RunState.MAX_HP, _run.gold]
		return
	for id: int in _buttons:
		(_buttons[id] as RewardCardButton).set_selected(id == _selected_id)
	if _selected_id == 0:
		_message_label.text = "入れ替える1枚目のカードを選んでください。"
	else:
		_message_label.text = "入れ替える相手を選んでください（同じカードをもう一度押すと選択を解除）。"


func _sync_row(row: HBoxContainer, cards: Array[RunCard]) -> void:
	for i in cards.size():
		var card: RunCard = cards[i]
		var button: RewardCardButton = _buttons.get(card.id)
		if button == null:
			button = RewardCardButton.create_owned(CardInstance.new(card.id, CardCatalog.get_definition(card.card), card.is_upgraded))
			button.pressed.connect(_on_card_pressed.bind(card.id))
			_buttons[card.id] = button
			row.add_child(button)
			if _view_only:
				# 選択肢ではないので減光しない：押せなくするのは、部品の _ready が済んでから（KingInfoDialog と同じ）。
				button.disabled = true
		elif button.get_parent() != row:
			button.get_parent().remove_child(button)
			row.add_child(button)
		row.move_child(button, i)


func _on_card_pressed(card_id: int) -> void:
	if _view_only:
		return
	if _selected_id == card_id:
		_selected_id = 0
	elif _selected_id == 0:
		_selected_id = card_id
	else:
		var error: String = _swap.call(_selected_id, card_id)
		if not error.is_empty():
			push_error("編成を変えられませんでした：%s" % error)
		_selected_id = 0
	_refresh()
