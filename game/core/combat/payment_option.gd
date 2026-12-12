class_name PaymentOption
extends RefCounted
## 支払い方1通り。種類（色・持ち越し）の並びと、それを実現する実マナのIDの並び（どちらも印字コストの左から右の順）。

var kinds: Array[ManaKind]
var payment: Array[int]


func _init(p_kinds: Array[ManaKind] = [], p_payment: Array[int] = []) -> void:
	kinds = p_kinds
	payment = p_payment
