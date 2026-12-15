class_name AttunementCondition
extends InscriptionCondition
## 同調：指定した色を、異なる2つの支払いイベント（実マナ1個の支払いごとに1件。返却されて再び払ったマナも別の1件）で使用した。
## 実際に払った色で判定する（白は指定した色）。

var color: int


static func create(p_color: int) -> AttunementCondition:
	if not ManaColor.is_defined(p_color):
		push_error("色が範囲外です：%d" % p_color)
		return null
	var condition := AttunementCondition.new()
	condition.color = p_color
	return condition


func is_met(usage: Usage) -> bool:
	var count: int = 0
	for play in usage.user.turn_record.plays:
		for paid_color in play.paid_colors:
			if paid_color == color:
				count += 1
	return count >= 2
