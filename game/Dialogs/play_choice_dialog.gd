class_name PlayChoiceDialog
extends Control
## カードを使う前の必要選択（M4-BAT-001：合法な支払い・対象・追加選択を確定してから消費する）。支払いを選んだ後に開き、
## 追加の支払い（天尽の任意の追加）と、使う前の選択（点火の返却対象・剥奪の破壊対象）を選ぶ。
## 何を選ばせるかは core（Battle.choice_prompts）の答えをそのまま出す。追加の支払いを変えると選択肢が変わるので、そのたびに聞き直す。
## 選び終えるまで「使用」は押せない。キャンセルでは何も変えない。見た目は PlayChoiceDialog.tscn と Theme、ここは状態の反映と入力だけ。

const SCENE_PATH: String = "res://Dialogs/PlayChoiceDialog.tscn"

var _battle: Battle = null
var _card: CardInstance = null
var _base: PlayRequest = null
var _on_use: Callable = Callable()
var _on_cancel: Callable = Callable()
## 追加で支払うマナのID（選んだ順）。
var _extra_ids: Array[int] = []
## 選択の種類（ChoicePromptKind）→ 選んだマナのID。色も選ぶ選択（再編・調律）は、選んだ途中までの {"mana", "color", "draw"} の辞書。
var _picks: Dictionary = {}
var _prompts: Array[ChoicePrompt] = []
## 「部品のID → 選択の部品」の対応。IDは選択の種類の文字列、色を選ぶ部品は「c」、調律の引く色を選ぶ部品は「d」を頭に付ける。
var _prompt_sections: Dictionary = {}
var _resolved: bool = false

@onready var _heading_label: Label = %HeadingLabel
@onready var _extra_section: ManaChoiceSection = %ExtraSection
@onready var _prompt_container: Control = %PromptSections
@onready var _cancel_button: Button = %CancelButton
@onready var _use_button: Button = %ConfirmButton


## base は支払いを選び終えた要求（追加の支払い・選択はまだ付いていない）。
## on_use は選び終えて「使用」を押したときに、選択を付けた要求（PlayRequest）で1回だけ呼ぶ。on_cancel はキャンセルを押したときに1回だけ呼ぶ。
static func create(battle: Battle, card: CardInstance, base: PlayRequest, on_use: Callable, on_cancel: Callable) -> PlayChoiceDialog:
	var dialog := (load(SCENE_PATH) as PackedScene).instantiate() as PlayChoiceDialog
	dialog._battle = battle
	dialog._card = card
	dialog._base = base
	dialog._on_use = on_use
	dialog._on_cancel = on_cancel
	return dialog


## 使う前に選択か追加の支払いが要るか。要らなければ、この画面を開かずにそのまま使う。
static func is_needed(battle: Battle, card: CardInstance, base: PlayRequest) -> bool:
	return card.effect.allows_extra_payment() or not battle.choice_prompts(base).is_empty()


func _ready() -> void:
	_heading_label.text = "%s：使う前に選ぶ" % _card.name
	_extra_section.visible = _card.effect.allows_extra_payment()
	_extra_section.option_pressed.connect(_on_extra_pressed)
	_cancel_button.pressed.connect(_cancel)
	_use_button.pressed.connect(_use_pressed)
	_refresh()


## 今の追加の支払いを付けた要求（選択はまだ付けない）。
func _request_with_extra() -> PlayRequest:
	return PlayRequest.new(_base.playable, _base.payment, null, _extra_ids.duplicate())


## 選択を付けた要求。選び終えていなければ null。
func _complete_request() -> PlayRequest:
	var request := _request_with_extra()
	for prompt in _prompts:
		if not _picks.has(prompt.kind) or not _is_pick_complete(prompt):
			return null
		prompt.apply_to(request, _picks[prompt.kind])
	return request


## この選択を選び終えているか。単純な選択はマナを選んでいれば、色も選ぶ選択はマナ・色（と引く色）がそろっていれば。
func _is_pick_complete(prompt: ChoicePrompt) -> bool:
	if not prompt.chooses_color:
		return true
	var pick: Dictionary = _picks[prompt.kind]
	return pick.has("mana") and pick.has("color") and (prompt.draw_colors.is_empty() or pick.has("draw"))


func _refresh() -> void:
	_prompts = _battle.choice_prompts(_request_with_extra())
	_refresh_picks()
	_render_extra()
	_render_prompts()
	var request := _complete_request()
	_use_button.disabled = _resolved or request == null or not _battle.can_play(request)


## 選択肢から消えた選びを捨て、選択肢が1つだけなら選んでおく。
func _refresh_picks() -> void:
	var valid: Dictionary = {}
	for prompt in _prompts:
		if prompt.chooses_color:
			valid[prompt.kind] = _refreshed_color_pick(prompt)
		elif _picks.has(prompt.kind) and prompt.accepts(_picks[prompt.kind]):
			valid[prompt.kind] = _picks[prompt.kind]
		elif prompt.options.size() == 1:
			valid[prompt.kind] = prompt.options[0].id
	_picks = valid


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


## 追加の支払いに選べるマナは、印字コストの支払いに使わない使えるマナ。
func _render_extra() -> void:
	if not _extra_section.visible:
		return

	var options: Array[Mana] = []
	for mana in _battle.active.available_mana:
		if not _base.payment.has(mana.id):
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
		var selected: Array[int] = []
		if not prompt.chooses_color:
			if _picks.has(prompt.kind):
				selected.append(_picks[prompt.kind])
			(_prompt_sections[str(prompt.kind)] as ManaChoiceSection).show_options(GameText.choice_prompt(prompt.kind), prompt.options, selected)
			continue
		_render_color_prompt(prompt)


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
	var section := (load("res://Parts/ManaChoiceSection.tscn") as PackedScene).instantiate() as ManaChoiceSection
	if id.begins_with("c"):
		section.option_pressed.connect(_on_color_pressed.bind(int(id.substr(1))))
	elif id.begins_with("d"):
		section.option_pressed.connect(_on_draw_color_pressed.bind(int(id.substr(1))))
	else:
		section.option_pressed.connect(_on_prompt_pressed.bind(int(id)))
	return section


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


func _on_color_pressed(color: int, kind: int) -> void:
	if _resolved:
		return

	(_picks[kind] as Dictionary)["color"] = color
	_refresh()


func _on_draw_color_pressed(face: int, kind: int) -> void:
	if _resolved:
		return

	(_picks[kind] as Dictionary)["draw"] = face
	_refresh()


func _use_pressed() -> void:
	var request := _complete_request()
	if _resolved or request == null:
		return

	_resolved = true
	_use_button.disabled = true
	_on_use.call(request)


func _cancel() -> void:
	if _resolved:
		return

	_resolved = true
	_on_cancel.call()
