class_name SubstitutePayment
extends RefCounted
## マナの代わりに、バリアまたはライフで印字コストの1枠を払う方式（M4-SIM-002 の結界代償・ライフ代替）。
## どちらも1枠につき AMOUNT を払い、使うカードの効果（CardEffect.substitute_payment）が認める方式だけ使える。
## 要求（PlayRequest.payment）では、代償で払う枠のマナIDの代わりに BARRIER_ID・LIFE_ID を入れる。

enum { NONE, BARRIER, LIFE }

## 1枠を代償で払うときに失うバリア・ライフの量。
const AMOUNT: int = 2
## 要求の支払いに入れる、代償で払う枠の印（実マナのIDは0以上なので重ならない）。
const BARRIER_ID: int = -1
const LIFE_ID: int = -2


## 要求の支払いの印が指す方式。マナのID（0以上）なら NONE。
static func of_payment_id(id: int) -> int:
	match id:
		BARRIER_ID:
			return BARRIER
		LIFE_ID:
			return LIFE
	return NONE


## 方式を要求の支払いの印にする。NONE は印を持たない（エラーにして0）。
static func payment_id_of(kind: int) -> int:
	match kind:
		BARRIER:
			return BARRIER_ID
		LIFE:
			return LIFE_ID
	push_error("代償の方式が不正です：%d" % kind)
	return 0


static func to_name(kind: int) -> String:
	match kind:
		BARRIER:
			return "バリア"
		LIFE:
			return "ライフ"
	return ""
