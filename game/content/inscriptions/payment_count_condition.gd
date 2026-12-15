class_name PaymentCountCondition
extends InscriptionCondition
## 支払いの個数の条件：同一ターンに払った実マナの個数（支払いイベントの数。返却されて再び払ったマナも、払うたびに別の1件）が
## 基準以上。数える実マナの出どころで、布石・蓄力（プール由来）、出し切り（当ターン抽選由来）、全力（すべて）に分かれる。

enum Source {
	## 出どころを問わない（全力）。
	ANY,
	## 前の自ターンにマナプールへ保存して持ち越したもの（布石・蓄力）。
	POOL,
	## 当ターンの抽選（追加抽選を含む）で得たもの（出し切り）。
	DRAWN,
}

var source: int
var threshold: int


static func create(p_source: int, p_threshold: int) -> PaymentCountCondition:
	if p_threshold < 1:
		push_error("基準の個数は1以上です：%d" % p_threshold)
		return null
	var condition := PaymentCountCondition.new()
	condition.source = p_source
	condition.threshold = p_threshold
	return condition


func is_met(usage: Usage) -> bool:
	var count: int = 0
	for play in usage.user.turn_record.plays:
		for mana in play.paid:
			if source == Source.ANY or (source == Source.POOL) == mana.is_carried:
				count += 1
	return count >= threshold
