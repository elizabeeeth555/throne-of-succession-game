class_name ManaEvent
extends RefCounted
## 特殊マナ・袋改変で起きたこと1件（戦闘ログの材料）。Battle が起きた順に記録し、進め役（BattleSession）がログへ写す。
## 作った後は書き換えない。

enum Kind {
	## 爆撃：相手の袋の1個を爆弾にした（from_token → to_token）。
	BOMB_PLACED,
	## 爆弾が抽選され、抽選枠1個を消費して爆発した（amount＝爆発の基礎ダメージ、damage＝適用結果）。
	BOMB_EXPLODED,
	## 三原色：現袋の通常色1個を白にした（persists＝補充用構成にも維持したか）。対象がなければ起きない。
	WHITENED,
	## 再編：袋の1個を通常色へ変えた（from_token → to_token）。
	REORGANIZED,
	## 調律：未使用の実マナ1個を別色へ変えた（from_color → to_color）。
	TUNED,
	## 攻撃強化マナを支払った（amount＝基礎ダメージ、damage＝適用結果）。
	ENHANCED_ATTACK,
	## 防御強化マナを支払った（amount＝得たバリア）。
	ENHANCED_BARRIER,
	## 粉砕：袋の1個を破壊した（from_token＝破壊した個体）。
	BAG_DESTROYED,
}

var kind: int
## 袋・マナの持ち主（爆発・白化・再編・調律）、強化マナの支払い側（強化）の陣営。爆撃は爆弾を置かれた陣営。
var side: int
var from_token: int = 0
var to_token: int = 0
var from_color: int = 0
var to_color: int = 0
var amount: int = 0
var persists: bool = false
var damage: DamageResult = null


func _init(p_kind: int = Kind.BOMB_PLACED, p_side: int = Side.HERO) -> void:
	kind = p_kind
	side = p_side
