class_name EnemyRoster
extends RefCounted
## マップに出る敵の一覧：ID・表示名と、マップの敵の候補表。
## 戦闘での定義（EnemyDefinition）は EnemyCatalog にあり、まだ定義のない敵もここではIDと名前を持つ。

const SOOT_BLADE_SENTRY: String = "soot_blade_sentry"
const FADED_HEXER: String = "faded_hexer"
const ASH_WALL_WARDEN: String = "ash_wall_warden"
const RUST_EXECUTIONER: String = "rust_executioner"
const BLACK_GLASS_GUARD: String = "black_glass_guard"
const ASH_BELL_PRIEST: String = "ash_bell_priest"
const FIRST_KING: String = "first_king"

const _NAMES: Dictionary = {
	SOOT_BLADE_SENTRY: "煤刃の衛兵",
	FADED_HEXER: "褪彩の呪術師",
	ASH_WALL_WARDEN: "灰壁の守衛",
	RUST_EXECUTIONER: "赤錆の処刑人",
	BLACK_GLASS_GUARD: "黒玻璃の近衛",
	ASH_BELL_PRIEST: "灰鐘の司祭",
	FIRST_KING: "初代王",
}

## マップの敵の候補：初戦は衛兵固定、序盤01〜04は衛兵／呪術師、中盤05〜08は通常敵4種、終盤09〜13は呪術師／守衛／処刑人、
## エリートは近衛／司祭の2種、王は初代王。
static var encounters: EncounterTable = EncounterTable.create(
	SOOT_BLADE_SENTRY,
	[SOOT_BLADE_SENTRY, FADED_HEXER] as Array[String],
	[SOOT_BLADE_SENTRY, FADED_HEXER, ASH_WALL_WARDEN, RUST_EXECUTIONER] as Array[String],
	[FADED_HEXER, ASH_WALL_WARDEN, RUST_EXECUTIONER] as Array[String],
	[BLACK_GLASS_GUARD, ASH_BELL_PRIEST] as Array[String],
	FIRST_KING)


## 敵の表示名。一覧にないIDなら push_error して空文字。
static func name_of(id: String) -> String:
	if not _NAMES.has(id):
		push_error("敵 %s は一覧にありません。" % id)
		return ""
	return _NAMES[id]
