class_name DepriveEffect
extends CardEffect
## 剥奪：直接・通常のダメージを与え、敵のマナプールの実マナ1個を選んで破壊する。敵のプールが空なら、代わりにバリアを得る。
## 空かどうかは使用の時点のプールで決める。選択（Usage.choice）は破壊する実マナのID。

## 与えるダメージ（通常, 強化後）。
var damage: Upgradable
## 敵のプールが空のときに代わりに得るバリア。
var fallback_barrier: int


## 負の値があれば push_error して null を返す。
static func create(p_damage: Upgradable, p_fallback_barrier: int) -> DepriveEffect:
	if p_damage.normal < 0 or p_damage.upgraded < 0 or p_fallback_barrier < 0:
		push_error("負の値は指定できません。")
		return null
	var effect := DepriveEffect.new()
	effect.damage = p_damage
	effect.fallback_barrier = p_fallback_barrier
	return effect


func choice_prompt(usage: Usage) -> ChoicePrompt:
	var pool: Array[Mana] = usage.opponent.pool
	if pool.is_empty():
		return null
	return ChoicePrompt.new(ChoicePromptKind.DESTROY_ENEMY_POOL_MANA, pool)


func find_error(usage: Usage) -> String:
	# プールが空なら選択の余地がない（選択が付いていたら不正）。選択の検証は合法性の判定が選択肢と照らして行う。
	return "選択を受け付けません。" if usage.choice != null and usage.opponent.pool.is_empty() else ""


func resolve(usage: Usage, context: EffectContext) -> void:
	var had_pool: bool = not usage.opponent.pool.is_empty()
	context.deal_damage(damage.get_value(usage.used.is_upgraded), DamageOrigin.DIRECT, DamageMitigation.NORMAL)
	if had_pool:
		context.destroy_opponent_pool_mana(usage.choice)
	else:
		context.gain_barrier(fallback_barrier)
