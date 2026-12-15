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
	if effect is IgnitePending:
		return "点火の返却"
	if effect is BarrierCarryPending:
		return "結界展延"
	if effect is InterceptPending:
		return "迎撃"
	if effect is ZanshinPending:
		return "残心"
	if effect is ZanshinBonusPending:
		return "残心の加算"
	if effect is WarfirePending:
		return "戦火"
	if effect is MirrorRealmPending:
		return "鏡界"
	if effect is MirrorSavedPending:
		return "鏡界の保存"
	if effect is GuardianOathPending:
		return "守護の誓い"
	if effect is ReflectiveArmorPending:
		return "反照の鎧"
	if effect is ReflectionPending:
		return "反照"
	if effect is InscriptionBonusPending:
		return "刻印：次カードへの加算"
	if effect is RecolorPending:
		return "刻印：彩換"
	if effect is PiercePending:
		return "刻印：穿孔"
	if effect is RestrainPending:
		return "刻印：牽制"
	if effect is RefluxPending:
		return "刻印：還流"
	if effect is BellRitualPending:
		return "砕鐘の儀の状態"
	push_error("この待機効果の名前は作れません：%s" % effect.key() if effect != null else "待機効果が指定されていません。")
	return ""
