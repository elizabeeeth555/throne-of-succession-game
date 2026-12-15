class_name PlayRecord
extends RefCounted
## カード・固有行動1回の使用の記録（ターン内の履歴の1件）。作った後に書き換えず、変えるときは新しい記録を作る。

## 使ったもの。
var used: Playable
## 支払った実マナ（印字コストの左から右の順）。読み取り専用。
var paid: Array[Mana]
## 実際に払った色（paid と同じ並び。白は指定した1色）。読み取り専用。
var paid_colors: Array[int]
## 本体の直接ダメージの結果（適用した順）。
var body_damage: Array[DamageResult]
## この使用で誘発した陣営の特性（誘発した順）。
var triggered: Array[CombatantTrait]
## この使用の後に発動した刻印。発動しなければ null。
var inscription: CombatInscription


func _init(p_used: Playable = null, p_paid: Array[Mana] = [], p_body_damage: Array[DamageResult] = [], p_triggered: Array[CombatantTrait] = [], p_paid_colors: Array[int] = [], p_inscription: CombatInscription = null) -> void:
	used = p_used
	inscription = p_inscription
	# 払った色が渡されなければ、面そのもの（白以外の色）で払ったものとする。
	paid_colors = p_paid_colors.duplicate()
	if paid_colors.is_empty():
		for mana in p_paid:
			paid_colors.append(mana.color)
	paid_colors.make_read_only()
	# 公開する配列は読み取り専用の写しにして、外から書き換えられないようにする。
	paid = p_paid.duplicate()
	paid.make_read_only()
	body_damage = p_body_damage.duplicate()
	body_damage.make_read_only()
	triggered = p_triggered.duplicate()
	triggered.make_read_only()


## 使ったものの種類（CardKind）。
func kind() -> int:
	return used.kind


func with_body_damage(result: DamageResult) -> PlayRecord:
	var damage: Array[DamageResult] = body_damage.duplicate()
	damage.append(result)
	return PlayRecord.new(used, paid, damage, triggered, paid_colors, inscription)


func with_triggered(trait_instance: CombatantTrait) -> PlayRecord:
	var list: Array[CombatantTrait] = triggered.duplicate()
	list.append(trait_instance)
	return PlayRecord.new(used, paid, body_damage, list, paid_colors, inscription)


func with_inscription(p_inscription: CombatInscription) -> PlayRecord:
	return PlayRecord.new(used, paid, body_damage, triggered, paid_colors, p_inscription)
