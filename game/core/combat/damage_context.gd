class_name DamageContext
extends RefCounted
## ダメージ1件の文脈。量と一緒に渡し、計算と、ダメージに反応する効果（受け手）が参照する。

## ダメージを与える陣営。
var source: int
## 発生源の使ったもの（カードの個体・固有行動）。カード・固有行動の効果によらないダメージでは null。
var source_playable: Playable
var origin: int
var mitigation: int
## 通常ダメージのうち、バリアに吸収されずにHPへ通す最大量。実際に通るのは、無効化の後の量を超えない分（総量は増やさない）。
## バリア無視のダメージは全量が通るので、指定できない（0にする）。
var piercing: int


## 引数が不正（列挙値が範囲外、貫通量が負、バリア無視に貫通量を指定）なら push_error して null を返す。
static func create(p_source: int, p_source_playable: Playable, p_origin: int, p_mitigation: int, p_piercing: int = 0) -> DamageContext:
	if not Side.is_defined(p_source) or not DamageOrigin.is_defined(p_origin) or not DamageMitigation.is_defined(p_mitigation):
		push_error("列挙値が範囲外です。")
		return null
	if p_piercing < 0:
		push_error("貫通量が負です：%d" % p_piercing)
		return null
	if p_mitigation == DamageMitigation.IGNORE_BARRIER and p_piercing > 0:
		push_error("バリア無視のダメージには貫通量を指定できません。")
		return null
	var context := DamageContext.new()
	context.source = p_source
	context.source_playable = p_source_playable
	context.origin = p_origin
	context.mitigation = p_mitigation
	context.piercing = p_piercing
	return context


## 発生源の使ったものの種類（CardKind）。カード・固有行動の効果によらないダメージでは null。
## 実際に与えた効果ではなく、カード・固有行動ごとに固定の種類。
func card_kind() -> Variant:
	return source_playable.kind if source_playable != null else null


## 直接ダメージか。
func is_direct() -> bool:
	return origin == DamageOrigin.DIRECT


## 直接攻撃か：使ったもの（カード本体・固有行動の本体）からの直接ダメージ。爆弾・強化マナ・刻印などは含めない。
## 実際に与えた効果の種類（攻撃／防御／補助）には関わらない。攻撃カードかどうかを見る効果は card_kind で別に判定する。
func is_direct_attack() -> bool:
	return is_direct() and source_playable != null
