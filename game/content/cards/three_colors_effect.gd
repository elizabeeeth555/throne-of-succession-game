class_name ThreeColorsEffect
extends CardEffect
## 三原色：この自ターンに、赤・青・黄をすべて払い終えているときだけ使える（実際に払った色で判定。白は指定した色。三原色自身の支払いは数えない）。
## 敵に直接・通常のダメージを与え、続けて自分の現在の袋の通常色1個を一様ランダムに白へ置き換える（袋が空なら先に補充。通常色がなければ白化は省略）。
## 通常版の白は次の補充で解除され、特殊強化（三原色＋）はこの戦闘の補充にも白を維持する。

## 与えるダメージ（通常, 強化後）。
var damage: Upgradable


static func create(p_damage: Upgradable) -> ThreeColorsEffect:
	if p_damage.normal <= 0 or p_damage.upgraded <= 0:
		push_error("正のダメージを指定します。")
		return null
	var effect := ThreeColorsEffect.new()
	effect.damage = p_damage
	return effect


func find_error(usage: Usage) -> String:
	if usage.choice != null:
		return "選択を受け付けません。"
	for color in [ManaColor.RED, ManaColor.BLUE, ManaColor.YELLOW]:
		if not usage.user.turn_record.has_paid_color(color):
			return "この自ターンに赤・青・黄をすべて払うまで使えません。"
	return ""


func resolve(usage: Usage, context: EffectContext) -> void:
	var upgraded: bool = usage.used.is_upgraded
	context.deal_damage(damage.get_value(upgraded), DamageOrigin.DIRECT, DamageMitigation.NORMAL)
	context.whiten_own_bag(upgraded)
