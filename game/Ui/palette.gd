class_name Palette
extends RefCounted
## 画面の色。値は承認済みモック（戦闘）の色に合わせる。

const BACKGROUND := Color("#1a212d")
const TEXT := Color("#e3e4e7")
const MUTED := Color("#a3adb9")
const GOLD := Color("#d3bd86")
const GOLD_LIGHT := Color("#efd69b")
const BARRIER_TEXT := Color("#a5c8e6")
const PANEL_BG := Color("#192230e8")
const PANEL_BORDER := Color("#596473")
const DIALOG_BG := Color("#202936")
const DIALOG_BORDER := Color("#a99262")
const SCRIM := Color("#070b13b5")
const BAR_BG := Color("#303743")
const ENEMY_HP := Color("#c77e75")
const HERO_HP := Color("#8eb7ac")
const PRIMARY_BG := Color("#493e2b")
const PRIMARY_TEXT := Color("#e9dbb4")
const BUTTON_BG := Color("#242e3c")
const BUTTON_BORDER := Color("#687484")
const ERROR := Color("#e08a7e")
const PLACEHOLDER := Color("#2a3442")

const _RED := Color("#cc7871")
const _BLUE := Color("#86aedb")
const _YELLOW := Color("#dbbd68")
const _ANY_SLOT := Color("#535f6f")


## マナの色（ManaColor）の表示色。
static func of_color(color: int) -> Color:
	match color:
		ManaColor.RED:
			return _RED
		ManaColor.BLUE:
			return _BLUE
		ManaColor.YELLOW:
			return _YELLOW
	push_error("マナの色が不正です：%d" % color)
	return MUTED


## コストの枠（CostSlot）の表示色。任意枠は灰色。
static func of_slot(slot: int) -> Color:
	match slot:
		CostSlot.RED:
			return _RED
		CostSlot.BLUE:
			return _BLUE
		CostSlot.YELLOW:
			return _YELLOW
		CostSlot.ANY:
			return _ANY_SLOT
	push_error("コストの枠が不正です：%d" % slot)
	return MUTED


## カードの枠の色（種類ごと。モックの攻撃＝赤系・防御＝青系・補助＝黄系）。
static func frame(kind: int) -> Color:
	match kind:
		CardKind.ATTACK:
			return Color("#825b60")
		CardKind.DEFENSE:
			return Color("#557c9b")
		CardKind.SUPPORT:
			return Color("#93804c")
	push_error("カードの種類が不正です：%d" % kind)
	return MUTED
