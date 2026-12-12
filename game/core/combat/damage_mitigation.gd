class_name DamageMitigation
extends RefCounted
## ダメージの軽減の軸。発生源の軸（DamageOrigin）とは別に持つ。

enum {
	## 通常：バリアが先に吸収し、残りをHPに与える。
	NORMAL,
	## バリア無視：バリアを削らず、全量をHPに与える。
	IGNORE_BARRIER,
}


static func is_defined(value: int) -> bool:
	return value == NORMAL or value == IGNORE_BARRIER
