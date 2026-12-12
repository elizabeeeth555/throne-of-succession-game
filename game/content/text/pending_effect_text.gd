class_name PendingEffectText
extends RefCounted
## 待機効果の表示用の短い名前。


## 待機効果欄に出す短い名前。名前を作れない待機効果なら push_error して空文字。
static func describe(effect: PendingEffect) -> String:
	if effect is BasicSupportPending:
		return "基本補助"
	if effect is AmplifyPending:
		return "増幅"
	if effect is ParryWatchPending:
		return "受け流しの監視"
	if effect is ParryExtraDrawPending:
		return "受け流しの追加抽選"
	push_error("この待機効果の名前は作れません：%s" % effect.key() if effect != null else "待機効果が指定されていません。")
	return ""
