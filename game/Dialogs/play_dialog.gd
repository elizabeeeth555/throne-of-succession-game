class_name PlayDialog
extends Control
## カードを使うときの縦型の画面（M4-UI-001）。1画面で、上から拡大カード詳細（CardDetail）、合法な支払い候補（印字コストの枠の順）、
## 必要なときだけ追加選択（天尽の任意の追加支払い、点火の返却・調律・再編・剥奪の対象など）、キャンセル／使用。
## 支払いの候補・自動選択（実質1通りなら選んでおく）・選び直しの整合は PaymentSelection、何を選ばせるかは core（Battle.choice_prompts）の答えを
## そのまま出す。支払いや追加の支払いを変えると選択肢が変わるので、そのたびに聞き直す。追加の支払いは初期未選択。
## 分岐術は、任意枠に払う色の枝を詳細の中で強調する。白で払うときは、払う色（ManaKind.paid_as）の枝。
## 選び終えるまで「使用」は押せない。キャンセルでは何も変えない。使用・キャンセルの通知は1回だけ（二重の解決を防ぐ）。
## 暗幕が背景の入力を止める。見た目は PlayDialog.tscn と Theme、ここは状態の反映と入力だけ。

const SCENE_PATH: String = "res://Dialogs/PlayDialog.tscn"
const _SLOT_SCENE_PATH: String = "res://Parts/PaymentSlotSection.tscn"
const _SECTION_SCENE_PATH: String = "res://Parts/ManaChoiceSection.tscn"
const _CARD_SECTION_SCENE_PATH: String = "res://Parts/CardChoiceSection.tscn"

var _battle: Battle = null
var _card: CardInstance = null
var _selection: PaymentSelection = null
var _on_use: Callable = Callable()
var _on_cancel: Callable = Callable()
## 追加で支払うマナのID（選んだ順）。
var _extra_ids: Array[int] = []
## 選択の種類（ChoicePromptKind）→ 選んだマナのID。色も選ぶ選択（再編・調律）は、選んだ途中までの {"mana", "color", "draw"} の辞書。
## カードを選ぶ選択（整列・底送り・サーチ）は、選んだカードの個体IDの配列（選んだ順）。
var _picks: Dictionary = {}
var _prompts: Array[ChoicePrompt] = []
## 「枠の番号 → 支払いの枠の部品」の対応。
var _slot_sections: Dictionary = {}
## 「部品のID → 選択の部品」の対応。IDは選択の種類の文字列、色を選ぶ部品は「c」、調律の引く色を選ぶ部品は「d」を頭に付ける。
var _prompt_sections: Dictionary = {}
var _resolved: bool = false

@onready var _detail: CardDetail = %CardDetail
@onready var _payment_slots: Control = %PaymentSlots
@onready var _extra_section: ManaChoiceSection = %ExtraSection
@onready var _prompt_container: Control = %PromptSections
@onready var _cancel_button: Button = %CancelButton
@onready var _use_button: Button = %ConfirmButton


## battle は今の戦闘、card は使うカード（英雄の手札）。
## on_use は選び終えて「使用」を押したときに、支払い・選択を付けた要求（PlayRequest）で1回だけ呼ぶ。on_cancel はキャンセルを押したときに1回だけ呼ぶ。
## 合法な支払いがない（使えない）カードなら null を返す。
static func create(battle: Battle, card: CardInstance, on_use: Callable, on_cancel: Callable) -> PlayDialog:
	var options := PaymentOptions.options_for(battle, card.key)
	if options.is_empty():
		return null
	var selection := PaymentSelection.create(card.key, options)
	if selection == null:
		return null

	var dialog := (load(SCENE_PATH) as PackedScene).instantiate() as PlayDialog
	dialog._battle = battle
	dialog._card = card
	dialog._selection = selection
	dialog._on_use = on_use
	dialog._on_cancel = on_cancel
	return dialog


func _ready() -> void:
	_detail.show_card(_card, _card.current_cost(_battle.active), _is_free())
	_extra_section.option_pressed.connect(_on_extra_pressed)
	_cancel_button.pressed.connect(_cancel)
	_use_button.pressed.connect(_use_pressed)
	_refresh()


## このターンコスト0で使えるカードか（響き札・予約砲）。
func _is_free() -> bool:
	var column: CardColumn = _battle.active.column
	return column != null and column.is_free(_card.key)


## 選び終えた要求。選び終えていなければ null（テストと表示の確認にも使う）。
func complete_request() -> PlayRequest:
	var request := _request_with_extra()
	if request == null:
		return null
	for prompt in _prompts:
		if not _picks.has(prompt.kind) or not _is_pick_complete(prompt):
			return null
		prompt.apply_to(request, _picks[prompt.kind])
	return request


## 支払いに今の追加の支払いを付けた要求（選択はまだ付けない）。支払いを選び終えていなければ null。
func _request_with_extra() -> PlayRequest:
	if not _selection.is_complete():
		return null
	var base := _selection.to_request()
	if base == null:
		return null
	return PlayRequest.new(base.playable, base.payment, null, _extra_ids.duplicate(), {}, base.payment_colors)


## この選択を選び終えているか。単純な選択はマナを選んでいれば、色も選ぶ選択はマナ・色（と引く色）がそろっていれば。
func _is_pick_complete(prompt: ChoicePrompt) -> bool:
	if prompt is CardChoicePrompt:
		return (_picks[prompt.kind] as Array).size() == (prompt as CardChoicePrompt).pick_count
	if not prompt.chooses_color:
		return true
	var pick: Dictionary = _picks[prompt.kind]
	return pick.has("mana") and pick.has("color") and (prompt.draw_colors.is_empty() or pick.has("draw"))


func _refresh() -> void:
	_render_payment()
	var base := _request_with_extra()
	if base != null:
		# 支払いを選び直して印字コストに回ったマナは、追加の支払いから外す。
		_extra_ids = _extra_ids.filter(func(id: int) -> bool: return not base.payment.has(id))
		base.extra_payment = _extra_ids.duplicate()
		_prompts = _battle.choice_prompts(base)
	else:
		_prompts = []
	_refresh_picks()
	_render_extra(base)
	_render_prompts()
	var request := complete_request()
	_use_button.disabled = _resolved or request == null or not _battle.can_play(request)


## 支払いの枠ごとに、払える種類（合法な実マナの種類だけ）を並べる。分岐術は任意枠に払う色の枝を強調する。
func _render_payment() -> void:
	var ids: Array[String] = []
	for slot in _selection.slot_count():
		ids.append(str(slot))
	PartSync.sync(_payment_slots, _slot_sections, ids, _create_slot_section)
	var cost: Array[int] = _card.current_cost(_battle.active)
	for slot in _selection.slot_count():
		var title := "%d枠目（%s）" % [slot + 1, GameText.slot(cost[slot])]
		(_slot_sections[str(slot)] as PaymentSlotSection).show_choices(title, _selection.choices_for(slot), _selection.selected_kind(slot))

	if _card.effect is BranchArtEffect and BranchArtEffect.BRANCH_SLOT_INDEX < _selection.slot_count():
		var kind := _selection.selected_kind(BranchArtEffect.BRANCH_SLOT_INDEX)
		_detail.show_branch(kind.paid_as if kind != null else -1)


func _create_slot_section(id: String) -> Node:
	var section := (load(_SLOT_SCENE_PATH) as PackedScene).instantiate() as PaymentSlotSection
	section.kind_pressed.connect(_on_slot_pressed.bind(int(id)))
	return section


## 選択肢から消えた選びを捨て、選択肢が1つだけなら選んでおく。
func _refresh_picks() -> void:
	var valid: Dictionary = {}
	for prompt in _prompts:
		if prompt is CardChoicePrompt:
			valid[prompt.kind] = _refreshed_card_pick(prompt as CardChoicePrompt)
		elif prompt.chooses_color:
			valid[prompt.kind] = _refreshed_color_pick(prompt)
		elif _picks.has(prompt.kind) and prompt.accepts(_picks[prompt.kind]):
			valid[prompt.kind] = _picks[prompt.kind]
		elif prompt.options.size() == 1:
			valid[prompt.kind] = prompt.options[0].id
	_picks = valid


## カードを選ぶ選択の、選びかけの値から、まだ選択肢にあるカードだけを残す。選ぶ順が要らず選択肢が選ぶ枚数ちょうどなら、全部選んでおく。
func _refreshed_card_pick(prompt: CardChoicePrompt) -> Array:
	var picked: Array = []
	for key in _picks.get(prompt.kind, []):
		if prompt.find_card(key) != null and picked.size() < prompt.pick_count:
			picked.append(key)
	if picked.is_empty() and not prompt.ordered and prompt.cards.size() == prompt.pick_count:
		for card in prompt.cards:
			picked.append(card.key)
	return picked


## 色も選ぶ選択の、選びかけの値から、まだ有効な部分だけを残す（マナが変われば色は選び直し）。
func _refreshed_color_pick(prompt: ChoicePrompt) -> Dictionary:
	var old: Dictionary = _picks.get(prompt.kind, {})
	var pick: Dictionary = {}
	if old.has("mana") and prompt.find_option(old["mana"]) != null:
		pick["mana"] = old["mana"]
	elif prompt.options.size() == 1:
		pick["mana"] = prompt.options[0].id
	if pick.has("mana"):
		var colors: Array[int] = ChoicePrompt.colors_for(prompt.find_option(pick["mana"]))
		if old.has("color") and colors.has(old["color"]):
			pick["color"] = old["color"]
		elif colors.size() == 1:
			pick["color"] = colors[0]
	if old.has("draw") and prompt.draw_colors.has(old["draw"]):
		pick["draw"] = old["draw"]
	elif prompt.draw_colors.size() == 1:
		pick["draw"] = prompt.draw_colors[0]
	return pick


## 追加の支払い（天尽）に選べるマナは、印字コストの支払いに使わない使えるマナ。支払いを選び終えるまでは出さない。
func _render_extra(base: PlayRequest) -> void:
	_extra_section.visible = _card.effect.allows_extra_payment() and base != null
	if not _extra_section.visible:
		return

	var options: Array[Mana] = []
	for mana in _battle.active.available_mana:
		if not base.payment.has(mana.id):
			options.append(mana)
	_extra_section.show_options("追加で支払うマナ（任意。選んだ個数ぶん強くなる）　追加%d個" % _extra_ids.size(), options, _extra_ids)


func _render_prompts() -> void:
	var ids: Array[String] = []
	for prompt in _prompts:
		ids.append(str(prompt.kind))
		if prompt.chooses_color:
			ids.append("c%d" % prompt.kind)
			if not prompt.draw_colors.is_empty():
				ids.append("d%d" % prompt.kind)
	PartSync.sync(_prompt_container, _prompt_sections, ids, _create_prompt_section)
	for prompt in _prompts:
		if prompt is CardChoicePrompt:
			var card_prompt := prompt as CardChoicePrompt
			(_prompt_sections[str(prompt.kind)] as CardChoiceSection).show_cards(GameText.choice_prompt(prompt.kind), card_prompt.cards, _picks[prompt.kind], card_prompt.ordered)
			continue
		if prompt.chooses_color:
			_render_color_prompt(prompt)
			continue
		var selected: Array[int] = []
		if _picks.has(prompt.kind):
			selected.append(_picks[prompt.kind])
		(_prompt_sections[str(prompt.kind)] as ManaChoiceSection).show_options(GameText.choice_prompt(prompt.kind), prompt.options, selected)


## 色も選ぶ選択：マナの部品、選んだマナを変えられる色の部品（マナを選ぶまでは隠す）、調律の特殊強化なら引く色の部品。
## 色の選択肢は、色（面）をIDにした仮のマナで表す（玉の表示を使い回す）。
func _render_color_prompt(prompt: ChoicePrompt) -> void:
	var pick: Dictionary = _picks[prompt.kind]
	var mana_selected: Array[int] = []
	if pick.has("mana"):
		mana_selected.append(pick["mana"])
	(_prompt_sections[str(prompt.kind)] as ManaChoiceSection).show_options(GameText.choice_prompt(prompt.kind), prompt.options, mana_selected)

	var color_section := _prompt_sections["c%d" % prompt.kind] as ManaChoiceSection
	var color_options: Array[Mana] = []
	var color_selected: Array[int] = []
	if pick.has("mana"):
		for color in ChoicePrompt.colors_for(prompt.find_option(pick["mana"])):
			color_options.append(Mana.new(color, color))
	if pick.has("color"):
		color_selected.append(pick["color"])
	color_section.visible = pick.has("mana")
	color_section.show_options(GameText.choice_prompt_color(prompt.kind), color_options, color_selected)

	if not prompt.draw_colors.is_empty():
		var draw_options: Array[Mana] = []
		for face in prompt.draw_colors:
			draw_options.append(Mana.new(face, face))
		var draw_selected: Array[int] = []
		if pick.has("draw"):
			draw_selected.append(pick["draw"])
		(_prompt_sections["d%d" % prompt.kind] as ManaChoiceSection).show_options(GameText.choice_prompt_draw_color(), draw_options, draw_selected)


func _create_prompt_section(id: String) -> Node:
	if _is_card_prompt_id(id):
		var card_section := (load(_CARD_SECTION_SCENE_PATH) as PackedScene).instantiate() as CardChoiceSection
		card_section.card_pressed.connect(_on_card_prompt_pressed.bind(int(id)))
		return card_section
	var section := (load(_SECTION_SCENE_PATH) as PackedScene).instantiate() as ManaChoiceSection
	if id.begins_with("c"):
		section.option_pressed.connect(_on_color_pressed.bind(int(id.substr(1))))
	elif id.begins_with("d"):
		section.option_pressed.connect(_on_draw_color_pressed.bind(int(id.substr(1))))
	else:
		section.option_pressed.connect(_on_prompt_pressed.bind(int(id)))
	return section


## 部品のIDがカードを選ぶ選択のものか（IDは選択の種類の文字列）。
func _is_card_prompt_id(id: String) -> bool:
	for prompt in _prompts:
		if prompt is CardChoicePrompt and str(prompt.kind) == id:
			return true
	return false


func _on_slot_pressed(index: int, slot: int) -> void:
	if _resolved:
		return

	var choices := _selection.choices_for(slot)
	if index < 0 or index >= choices.size():
		return
	_selection.select(slot, choices[index])
	_refresh()


func _on_extra_pressed(mana_id: int) -> void:
	if _resolved:
		return

	if _extra_ids.has(mana_id):
		_extra_ids.erase(mana_id)
	else:
		_extra_ids.append(mana_id)
	_refresh()


func _on_prompt_pressed(mana_id: int, kind: int) -> void:
	if _resolved:
		return

	if _picks.get(kind) is Dictionary:
		(_picks[kind] as Dictionary)["mana"] = mana_id
	else:
		_picks[kind] = mana_id
	_refresh()


## カードを選ぶ選択：選んでいるカードを押すと外し、選んでいないカードを押すと選ぶ（選び終えていれば、選ぶ順が要らない選択は古い選びから入れ替える）。
func _on_card_prompt_pressed(key: int, kind: int) -> void:
	if _resolved or not (_picks.get(kind) is Array):
		return

	var prompt: CardChoicePrompt = null
	for candidate in _prompts:
		if candidate.kind == kind:
			prompt = candidate as CardChoicePrompt
	if prompt == null or prompt.find_card(key) == null:
		return

	var picked: Array = _picks[kind]
	if picked.has(key):
		picked.erase(key)
	else:
		if picked.size() >= prompt.pick_count:
			if prompt.ordered:
				return
			picked.pop_front()
		picked.append(key)
	_refresh()


func _on_color_pressed(color: int, kind: int) -> void:
	if _resolved or not (_picks.get(kind) is Dictionary):
		return

	(_picks[kind] as Dictionary)["color"] = color
	_refresh()


func _on_draw_color_pressed(face: int, kind: int) -> void:
	if _resolved or not (_picks.get(kind) is Dictionary):
		return

	(_picks[kind] as Dictionary)["draw"] = face
	_refresh()


func _use_pressed() -> void:
	var request := complete_request()
	if _resolved or request == null or not _battle.can_play(request):
		return

	_resolved = true
	_use_button.disabled = true
	_on_use.call(request)


func _cancel() -> void:
	if _resolved:
		return

	_resolved = true
	_on_cancel.call()
