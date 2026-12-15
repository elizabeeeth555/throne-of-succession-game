class_name ReflectionPending
extends PendingEffect
## 反照の鎧が無効にした直接ダメージの合計を持ち、次の敵ターンの最初の直接攻撃に「反照×3」を一度だけ加算（加算の段）して消費する。
## 反照は、無効にした合計の半分（切り上げ）で、上限は REFLECTION_CAP。敵が攻撃しなければ自ターンの終了で失効する。

## 反照の上限。
const REFLECTION_CAP: int = 6
## 反照にかける倍。
const MULTIPLIER: int = 3

## 無効にした直接ダメージの合計。
var nullified_total: int


func _init(p_nullified_total: int = 0) -> void:
	nullified_total = p_nullified_total


## 反照（無効にした合計の半分切り上げ、上限あり）。
func reflection() -> int:
	return mini((nullified_total + 1) / 2, REFLECTION_CAP)


## 加算するダメージ（反照×3）。
func bonus() -> int:
	return reflection() * MULTIPLIER


func key() -> String:
	return PendingEffectKeys.REFLECTION


func expiry() -> int:
	return PendingEffectExpiry.OWNER_TURN_END


func modify_outgoing(value: OutgoingValue) -> OutgoingModification:
	if value.kind == OutgoingValueKind.DAMAGE and value.body != null and value.base_amount > 0 and value.damage != null and value.damage.is_direct():
		return OutgoingModification.new(bonus(), true)
	return OutgoingModification.none()
