class_name DamageOrigin
extends RefCounted
## ダメージの発生源の軸。軽減の軸（DamageMitigation）とは別に持つ。

enum {
	## 直接：カード本体・固有行動の本体によるダメージ。
	DIRECT,
	## 独立：強化マナ・刻印など、カード本体とは独立した発生源のダメージ。
	INDEPENDENT,
}


static func is_defined(value: int) -> bool:
	return value == DIRECT or value == INDEPENDENT
