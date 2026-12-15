class_name PoolBreakEffect
extends CardEffect
## 褪彩の呪術師の固有行動の効果：相手に直接・通常のダメージを与え、相手のマナプールの実マナ1個を破壊する。
## 相手のプールが空でもダメージは解決し、破壊だけを省く（剥奪と違い、代わりのバリアはない）。
## 破壊する個体は選択（Usage.choice）で受け取る。呪術師の行動の選び方（PriorityActionStrategy）が、合法なプール個体から選ぶ。

## 与えるダメージ。
var damage: int


## ダメージが1未満なら push_error して null を返す。
static func create(p_damage: int) -> PoolBreakEffect:
	if p_damage < 1:
		push_error("ダメージは1以上です：%d" % p_damage)
		return null
	var effect := PoolBreakEffect.new()
	effect.damage = p_damage
	return effect


func choice_prompt(usage: Usage) -> ChoicePrompt:
	var pool: Array[Mana] = usage.opponent.pool
	if pool.is_empty():
		return null
	return ChoicePrompt.new(ChoicePromptKind.DESTROY_ENEMY_POOL_MANA, pool)


func find_error(usage: Usage) -> String:
	# プールが空なら選択の余地がない（選択が付いていたら不正）。プールがあるときの選択の検証は合法性の判定が選択肢と照らして行う。
	return "選択を受け付けません。" if usage.choice != null and usage.opponent.pool.is_empty() else ""


func resolve(usage: Usage, context: EffectContext) -> void:
	var had_pool: bool = not usage.opponent.pool.is_empty()
	context.deal_damage(damage, DamageOrigin.DIRECT, DamageMitigation.NORMAL)
	if had_pool:
		context.destroy_opponent_pool_mana(usage.choice)
