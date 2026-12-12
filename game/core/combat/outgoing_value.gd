class_name OutgoingValue
extends RefCounted
## 待機効果の持ち主が出す値1件（修正の前）。待機効果はこれを見て修正するかを決める。

## ダメージかバリアか（OutgoingValueKind）。
var kind: int
## 効果が確定した基礎値。
var base_amount: int
## 値を出したカード・固有行動の使用。本体によらない値では null。
var body: Usage
## ダメージの文脈。バリアでは null。
var damage: DamageContext


func _init(p_kind: int = OutgoingValueKind.DAMAGE, p_base_amount: int = 0, p_body: Usage = null, p_damage: DamageContext = null) -> void:
	kind = p_kind
	base_amount = p_base_amount
	body = p_body
	damage = p_damage
