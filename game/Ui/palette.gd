class_name Palette
extends RefCounted
## 画面の色。値は承認済みモック（戦闘）の色に合わせる。

const BACKGROUND := Color("#1a212d")
const TEXT := Color("#e3e4e7")
const MUTED := Color("#a3adb9")
const GOLD := Color("#d3bd86")
const GOLD_LIGHT := Color("#efd69b")
const DIALOG_BG := Color("#202936")
const DIALOG_BORDER := Color("#a99262")
const SCRIM := Color("#070b13b5")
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
const _WHITE := Color("#eeeadf")
const _BOMB := Color("#3a3f4b")


## マナの色（ManaColor）の表示色。
static func of_color(color: int) -> Color:
	match color:
		ManaColor.RED:
			return _RED
		ManaColor.BLUE:
			return _BLUE
		ManaColor.YELLOW:
			return _YELLOW
		ManaColor.WHITE:
			return _WHITE
		ManaColor.BOMB:
			return _BOMB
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
