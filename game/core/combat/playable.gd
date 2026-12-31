class_name Playable
extends RefCounted
## 陣営が使えるもの（カードの個体・固有行動）の共通の型。要求（PlayRequest）で key を指して使い、
## 解決（Usage）・ダメージの文脈・ターン内の履歴には「使ったもの」として渡す。
## どちらも同じ効果の仕組み（CardEffect）・合法性の判定・解決順の段で扱い、違いは使用制限だけにする。
## 派生が値を設定する。

## 陣営の中でこれを指す値。要求で指定し、陣営の中で一意。カードは個体ID（int）、固有行動はID（String）。
var key: Variant = null
## 種類（CardKind）。実際に与えた効果によらず固定。ダメージの文脈が参照する。
var kind: int = CardKind.ATTACK
## 印字コスト（CostSlotの並び）。支払いはこの順（左から右）に1枠1個の実マナを割り当てる。
var cost: Array[int] = []
var effect: CardEffect = null
## 強化済みか。効果が強化で変わる数値を選ぶのに使う。
var is_upgraded: bool = false
var usage_limit: int = UsageLimit.ONCE_PER_TURN


## 使う陣営の今の状態での印字コスト（効果が枠を減らすことがある。CardEffect.cost_for）。
func current_cost(user: Combatant) -> Array[int]:
	# このターンにコスト0で使えるカード（M4-SIM-002 の響き札・予約砲）は枠がない。
	if user.column != null and user.column.is_free(key):
		return [] as Array[int]
	return effect.cost_for(cost, user) if effect != null else cost


func _to_string() -> String:
	return str(key)
