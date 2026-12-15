class_name NextCardBonusInscriptionEffect
extends InscriptionEffect
## 次のカードの正のダメージ／バリアに加算する待機効果を付ける（増強＋3・初期刻印の技の専用弱効果＋1）。
## 付けたカード自身には反応せず、次のカード1枚の解決で消費する。使わなければ持ち主の次の自ターン終了で失効する。
## 同じキーの待機効果が残っていれば重ならない（付けない）。

var bonus: int
var _key: String


static func create(p_key: String, p_bonus: int) -> NextCardBonusInscriptionEffect:
	if p_bonus <= 0 or p_key == "":
		push_error("加算は1以上、キーは空でない値です。")
		return null
	var effect := NextCardBonusInscriptionEffect.new()
	effect._key = p_key
	effect.bonus = p_bonus
	return effect


func resolve(context: InscriptionContext) -> void:
	context.add_own_pending_effect(InscriptionBonusPending.new(_key, bonus))
