extends RefCounted
## 共通土台のテスト用の待機効果。キーと期限だけを持ち、フックでは何もしない。性質を足すものは派生型で表す。
## カタログの待機効果（content）から切り離し、共通土台のテストが具体的な効果の変更に引きずられないようにする。


class TestPending extends PendingEffect:
	var key_value: String
	var expiry_value: int

	func _init(p_key: String, p_expiry: int = PendingEffectExpiry.OWNER_NEXT_TURN_START) -> void:
		key_value = p_key
		expiry_value = p_expiry

	func key() -> String:
		return key_value

	func expiry() -> int:
		return expiry_value


## 持ち主が出す正の値（ダメージ・バリア）に決めた量を足す。consume なら足した値を出したことで消費する。
class AddingPending extends TestPending:
	var addition: int
	var consume: bool

	func _init(p_key: String, p_addition: int, p_consume: bool) -> void:
		super(p_key)
		addition = p_addition
		consume = p_consume

	func modify_outgoing(value: OutgoingValue) -> OutgoingModification:
		return OutgoingModification.new(addition, consume) if value.base_amount > 0 else OutgoingModification.none()


## 持ち主が出す正の値（ダメージ・バリア）に決めた倍率（百分率）をかける。消費はしない。
class MultiplyingPending extends TestPending:
	var multiplier_percent: int

	func _init(p_key: String, p_multiplier_percent: int) -> void:
		super(p_key)
		multiplier_percent = p_multiplier_percent

	func modify_outgoing(value: OutgoingValue) -> OutgoingModification:
		return OutgoingModification.new(0, false, multiplier_percent) if value.base_amount > 0 else OutgoingModification.none()


## 持ち主の次の使用で、値の修正によらず消費する。
class ConsumedByPlayPending extends TestPending:
	func is_consumed_by(_usage: Usage) -> bool:
		return true


## 受けたダメージの通知を記録する（[文脈, 結果] の並び）。
class DamageRecordingPending extends TestPending:
	var log: Array

	func _init(p_key: String, p_log: Array) -> void:
		super(p_key)
		log = p_log

	func on_damage_taken(context: DamageContext, result: DamageResult, _effect_context: PendingEffectContext) -> void:
		log.append([context, result])


## 受けたダメージの通知で、決めた操作をする。
class DamageReactingPending extends TestPending:
	var react: Callable

	func _init(p_key: String, p_react: Callable) -> void:
		super(p_key)
		react = p_react

	func on_damage_taken(_context: DamageContext, _result: DamageResult, effect_context: PendingEffectContext) -> void:
		react.call(effect_context)


## 持ち主の自ターン開始で、決めた操作をする。
class TurnStartPending extends TestPending:
	var react: Callable

	func _init(p_key: String, p_react: Callable, p_expiry: int = PendingEffectExpiry.OWNER_NEXT_TURN_START) -> void:
		super(p_key, p_expiry)
		react = p_react

	func on_owner_turn_started(effect_context: PendingEffectContext) -> void:
		react.call(effect_context)


## 持ち主の自ターン開始で自分を消費し、同じキー・同じ値の待機効果（自分の複製）を付け直す。
class ReattachingPending extends TestPending:
	func on_owner_turn_started(effect_context: PendingEffectContext) -> void:
		effect_context.consume()
		effect_context.add_pending_effect(ReattachingPending.new(key_value))


## 待機効果を付けるテスト用の効果。宣言したキー・即時効果の有無に従い、即時効果（バリア）を解決してから待機効果を付ける。
class PendingSourceEffect extends CardEffect:
	var _key: String
	var _immediate_barrier: int
	var _create: Callable
	var _after_attach: Callable
	## 直前の解決で待機効果を付けられたか（まだ解決していなければ null）。
	var last_attached: Variant = null

	## key は付ける待機効果のキー（宣言）。immediate_barrier は即時効果として得るバリア（0なら即時効果を持たない）。
	## create は付ける待機効果を作る関数。after_attach は待機効果を付けた後に、同じ本体の中で続けて行う操作。
	func _init(key: String, immediate_barrier: int, create: Callable, after_attach: Callable = Callable()) -> void:
		_key = key
		_immediate_barrier = immediate_barrier
		_create = create
		_after_attach = after_attach

	func declares_pending_effect() -> bool:
		return true

	func pending_effect_key() -> String:
		return _key

	func has_immediate_effect() -> bool:
		return _immediate_barrier > 0

	func resolve(_usage: Usage, context: EffectContext) -> void:
		if _immediate_barrier > 0:
			context.gain_barrier(_immediate_barrier)
		last_attached = context.add_pending_effect(_create.call())
		if _after_attach.is_valid():
			_after_attach.call(context)


## 待機効果を宣言し、本体では決めた操作をする効果。
class DecidingThenOperatingEffect extends CardEffect:
	var _key: String
	var _resolve: Callable

	func _init(key: String, resolve_action: Callable) -> void:
		_key = key
		_resolve = resolve_action

	func declares_pending_effect() -> bool:
		return true

	func pending_effect_key() -> String:
		return _key

	func resolve(_usage: Usage, context: EffectContext) -> void:
		_resolve.call(context)
