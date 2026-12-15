class_name TenjinEffect
extends CardEffect
## 天尽（レア）：印字コストに加えて任意の実マナを追加で支払える。追加0・1・2・3個で決まったダメージ、以降は1個ごとに加算。上限なし。
## 追加2個以上のとき、本体で実際に削った敵バリアの conversion_percent（切り捨て）を、バリアを無視した追加ダメージとしてHPへ与える。
## 追加ダメージは本体の直接ダメージに続く独立のダメージで、待機効果の修正を受けない。

## 追加の個数ごとのダメージ（添字が追加の個数。0〜3）。
var damages: Array[int]
## 追加が最後の添字を超えたときの、追加1個ごとの加算。
var per_extra_beyond: int
## 追加ダメージを与える追加の個数の下限。
var conversion_threshold: int
## 削った敵バリアのうち、HPへの追加ダメージにする割合（百分率。通常, 強化後）。
var conversion_percent: Upgradable


## 負の値・空の表があれば push_error して null を返す。
static func create(p_damages: Array[int], p_per_extra_beyond: int, p_conversion_threshold: int, p_conversion_percent: Upgradable) -> TenjinEffect:
	if p_damages.is_empty() or p_per_extra_beyond < 0 or p_conversion_threshold < 0 or p_conversion_percent.normal < 0 or p_conversion_percent.upgraded < 0:
		push_error("値が正しくありません。")
		return null
	for value in p_damages:
		if value < 0:
			push_error("負の値は指定できません。")
			return null
	var effect := TenjinEffect.new()
	effect.damages = p_damages.duplicate()
	effect.per_extra_beyond = p_per_extra_beyond
	effect.conversion_threshold = p_conversion_threshold
	effect.conversion_percent = p_conversion_percent
	return effect


func find_error(usage: Usage) -> String:
	return "" if usage.choice == null else "選択を受け付けません。"


func allows_extra_payment() -> bool:
	return true


## 追加で n 個支払ったときの本体のダメージ。
func damage_for(extra_count: int) -> int:
	var last: int = damages.size() - 1
	if extra_count <= last:
		return damages[extra_count]
	return damages[last] + per_extra_beyond * (extra_count - last)


func resolve(usage: Usage, context: EffectContext) -> void:
	var extra_count: int = usage.extra_paid_count
	var result: DamageResult = context.deal_damage(damage_for(extra_count), DamageOrigin.DIRECT, DamageMitigation.NORMAL)
	if extra_count < conversion_threshold:
		return
	@warning_ignore("integer_division")
	var converted: int = result.barrier_damage * conversion_percent.get_value(usage.used.is_upgraded) / 100
	if converted > 0:
		context.deal_follow_up_damage(converted)
