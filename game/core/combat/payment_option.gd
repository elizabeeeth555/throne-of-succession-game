class_name PaymentOption
extends RefCounted
## 支払い方1通り。種類（面・持ち越し・強化・払う色）の並びと、それを実現する実マナのIDの並びと、枠ごとに払う色
## （どれも印字コストの左から右の順）。

var kinds: Array[ManaKind]
var payment: Array[int]
## 枠ごとに払う色（PlayRequest.payment_colors に入れる）。
var paid_colors: Array[int]


func _init(p_kinds: Array[ManaKind] = [], p_payment: Array[int] = [], p_paid_colors: Array[int] = []) -> void:
	kinds = p_kinds
	payment = p_payment
	paid_colors = p_paid_colors
