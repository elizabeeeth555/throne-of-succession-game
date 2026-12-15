class_name PendingEffectChip
extends PanelContainer
## 待機効果1つのアイコン（小さなチップ）。ホバーのツールチップに効果の名前（PendingEffectText.describe）を出す。
## 見た目は PendingEffectChip.tscn と Theme の型バリエーション（PendingChip〜）、ここは記号・種類・ツールチップの反映だけ。

const SCENE_PATH: String = "res://Parts/PendingEffectChip.tscn"

## 補助の色のチップに出す、待機効果のキーごとの記号（専用の色を持たないもの）。
const _SUPPORT_SYMBOLS: Dictionary = {
	PendingEffectKeys.IGNITE: "点",
	PendingEffectKeys.BARRIER_CARRY: "展",
	PendingEffectKeys.INTERCEPT: "迎",
	PendingEffectKeys.ZANSHIN: "残",
	PendingEffectKeys.ZANSHIN_BONUS: "残",
	PendingEffectKeys.WARFIRE: "戦",
	PendingEffectKeys.MIRROR_REALM: "鏡",
	PendingEffectKeys.MIRROR_SAVED: "鏡",
	PendingEffectKeys.GUARDIAN_OATH: "誓",
	PendingEffectKeys.INSCRIPTION_EMPOWER: "刻",
	PendingEffectKeys.INSCRIPTION_STARTER_BONUS: "刻",
	PendingEffectKeys.INSCRIPTION_RECOLOR: "彩",
	PendingEffectKeys.INSCRIPTION_PIERCE: "穿",
	PendingEffectKeys.INSCRIPTION_RESTRAIN: "牽",
	PendingEffectKeys.INSCRIPTION_REFLUX: "還",
}

@onready var _symbol_label: Label = %SymbolLabel


static func create() -> PendingEffectChip:
	return (load(SCENE_PATH) as PackedScene).instantiate() as PendingEffectChip


func show_effect(effect: PendingEffect) -> void:
	var look := _look(effect)
	theme_type_variation = look["panel"]
	_symbol_label.theme_type_variation = look["label"]
	_symbol_label.text = look["symbol"]
	tooltip_text = _describe(effect)


static func _describe(effect: PendingEffect) -> String:
	var text: String = PendingEffectText.describe(effect)
	return text if not text.is_empty() else "待機効果"


## チップの1文字の記号と型バリエーション。知らない種類は「？」にして、表示が止まらないようにする。
static func _look(effect: PendingEffect) -> Dictionary:
	if effect is BasicSupportPending:
		return {"symbol": "補", "panel": &"PendingChipSupport", "label": &"PendingChipSupportLabel"}
	if effect is AmplifyPending:
		return {"symbol": "増", "panel": &"PendingChipAmplify", "label": &"PendingChipAmplifyLabel"}
	if effect is ParryWatchPending:
		return {"symbol": "受", "panel": &"PendingChipParryWatch", "label": &"PendingChipParryWatchLabel"}
	if effect is ParryExtraDrawPending:
		return {"symbol": "抽", "panel": &"PendingChipParryExtraDraw", "label": &"PendingChipParryExtraDrawLabel"}
	# 迎撃・残心・戦火・鏡界・守護の誓いなどは、専用の色を決めるまで補助の色のチップに記号だけ変える。
	var symbol: String = _SUPPORT_SYMBOLS.get(effect.key(), "")
	if symbol != "":
		return {"symbol": symbol, "panel": &"PendingChipSupport", "label": &"PendingChipSupportLabel"}
	return {"symbol": "？", "panel": &"PendingChipUnknown", "label": &"PendingChipUnknownLabel"}
