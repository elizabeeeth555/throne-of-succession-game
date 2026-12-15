class_name CardOfferPanel
extends Control
## カード候補の提示と、獲得・見送りの入力（M4-REWARD-001）。戦闘の勝利報酬（RewardScreen）とカード獲得イベント（CardEventScreen）が共有する。
## 見た目と配置は CardOfferPanel.tscn、ここは状態の反映と入力だけ。画面全体の大きさで、候補・ボタン・交換ダイアログの置き場所をシーンが決める。
##
## 候補は1枚選べる（選択は金枠、同じ候補の再クリックで解除、未選択では「獲得する」を押せない）。「見送る」はいつでも押せる。
## 所持カードが上限（9枚）のときは、「獲得する」の後に交換ダイアログで手放す1枚を選ぶ。キャンセルでは構成も提示も選択も変えない。
## 獲得・見送りの通知は1回だけ行う（押した後は操作を受け付けない）。

const SCENE_PATH: String = "res://Parts/CardOfferPanel.tscn"
const _NO_CANDIDATES_TEXT: String = "獲得できるカードがありません"
const _WAITING_TEXT: String = "流派を選ぶと、候補が決まります"

var _run: RunState = null
var _offer: RewardOffer = null
var _on_claim: Callable = Callable()
var _on_skip: Callable = Callable()
## 提示順の候補の部品。
var _cards: Array[RewardCardButton] = []
## 選択中の候補の番号。未選択は -1。
var _selected: int = -1
var _acted: bool = false
var _exchange: ExchangeDialog = null

@onready var _candidate_row: HBoxContainer = %CandidateRow
@onready var _notice_label: Label = %NoticeLabel
@onready var _skip_button: Button = %SkipButton
@onready var _confirm_button: Button = %ConfirmButton
@onready var _dialog_layer: Control = %DialogLayer


static func create() -> CardOfferPanel:
	return (load(SCENE_PATH) as PackedScene).instantiate() as CardOfferPanel


## run は所持カードの表示と交換の判定に使うラン、offer は提示中の候補（null は「まだ候補が決まっていない」。カード獲得イベントの流派を選ぶ前）。
## on_claim は獲得が確定したときに（候補の番号, 交換で手放すカードの個体ID。交換なしは0）で、on_skip は見送りが確定したときに、どちらも1回だけ呼ぶ。
## 部品を画面へ置いた後（_ready の後）に呼ぶ。
func setup(run: RunState, offer: RewardOffer, on_claim: Callable, on_skip: Callable) -> void:
	_run = run
	_offer = offer
	_on_claim = on_claim
	_on_skip = on_skip

	if offer != null:
		for i in offer.cards.size():
			var card := RewardCardButton.create(CardInstance.new(i + 1, CardCatalog.get_definition(offer.cards[i]), false))
			card.pressed.connect(_toggle.bind(i))
			_cards.append(card)
			_candidate_row.add_child(card)
	_notice_label.visible = offer == null or offer.cards.is_empty()
	_notice_label.text = _WAITING_TEXT if offer == null else _NO_CANDIDATES_TEXT
	_skip_button.pressed.connect(_on_skip_pressed)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_update_selection()


## 選択中の候補の番号。未選択は -1。
func selected_index() -> int:
	return _selected


func _toggle(index: int) -> void:
	if _acted or _exchange != null:
		return
	_selected = -1 if _selected == index else index
	_update_selection()


func _update_selection() -> void:
	for i in _cards.size():
		_cards[i].set_selected(i == _selected)
	_confirm_button.disabled = _selected < 0 or _acted
	_skip_button.disabled = _acted


func _on_confirm_pressed() -> void:
	if _selected < 0 or _acted or _exchange != null:
		return
	if not _run.needs_exchange():
		_finish_claim(0)
		return

	var gain: CardDefinition = CardCatalog.get_definition(_offer.cards[_selected])
	_exchange = ExchangeDialog.create(gain.name, _run.deck, _run.reserve)
	_exchange.confirmed.connect(_finish_claim)
	_exchange.cancelled.connect(_close_exchange)
	_dialog_layer.add_child(_exchange)


## 交換のキャンセル：ダイアログを閉じるだけで、構成・提示・選択はそのまま。
func _close_exchange() -> void:
	if _exchange == null:
		return
	_dialog_layer.remove_child(_exchange)
	_exchange.queue_free()
	_exchange = null


func _finish_claim(replace_card_id: int) -> void:
	if _acted:
		return
	_acted = true
	_update_selection()
	_on_claim.call(_selected, replace_card_id)


func _on_skip_pressed() -> void:
	if _acted or _exchange != null:
		return
	_acted = true
	_update_selection()
	_on_skip.call()
