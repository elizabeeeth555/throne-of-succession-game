class_name InscriptionPool
extends RefCounted
## 刻印工房（M4-INS-002）の母集団：条件の難度（低・中・高）ごとの条件ID、効果の区分（基本・戦術・強力）ごとの効果ID、色を指定する条件。
## 具体的な条件・効果はゲームの中身から渡す。並びは抽選の順序になるので、渡された順を保つ。

## 条件の難度（TIERS の添字）。
enum Tier { LOW, MEDIUM, HIGH }
## 効果の区分（CATEGORIES の添字）。
enum Category { BASIC, TACTICAL, STRONG }

## 条件難度ごとの効果区分の比率（％。基本／戦術／強力）。初回試遊値。
const CATEGORY_PERCENTS: Array = [[70, 25, 5], [55, 30, 15], [35, 40, 25]]

var _conditions: Array = []
var _effects: Array = []
var _color_conditions: Array[String] = []


## conditions は低・中・高の順の条件ID、effects は基本・戦術・強力の順の効果ID、color_conditions は色を指定する条件ID（conditions のどれか）。
## 難度・区分ごとに候補が足りない（条件は現条件を除いて1個、効果は現効果と1個目を除いて1個が残らない）、書式が正しくない、重複がある場合は push_error して null。
static func create(conditions: Array, effects: Array, color_conditions: Array[String]) -> InscriptionPool:
	if conditions.size() != Tier.size() or effects.size() != Category.size():
		push_error("条件は難度3区分、効果は区分3つで渡してください。")
		return null
	var pool := InscriptionPool.new()
	var seen: Dictionary = {}
	for group in conditions:
		var ids: Array[String] = []
		ids.assign(group)
		if ids.size() < 2:
			push_error("条件は難度ごとに2個以上必要です（現条件を除いても1個残すため）。")
			return null
		for id in ids:
			if not InscriptionConditionId.is_valid(id) or seen.has(id):
				push_error("条件のIDが正しくないか重複しています：%s" % id)
				return null
			seen[id] = true
		pool._conditions.append(ids)
	seen = {}
	for group in effects:
		var ids: Array[String] = []
		ids.assign(group)
		if ids.size() < 3:
			push_error("効果は区分ごとに3個以上必要です（現効果と1個目を除いても1個残すため）。")
			return null
		for id in ids:
			if not InscriptionEffectId.is_valid(id) or seen.has(id):
				push_error("効果のIDが正しくないか重複しています：%s" % id)
				return null
			seen[id] = true
		pool._effects.append(ids)
	for id in color_conditions:
		if tier_of_in(pool._conditions, id) < 0:
			push_error("色を指定する条件が条件の中にありません：%s" % id)
			return null
	pool._color_conditions = color_conditions.duplicate()
	return pool


## 難度の条件ID（渡された順）。
func conditions_in(tier: int) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(_conditions[tier])
	return ids


## 区分の効果ID（渡された順）。
func effects_in(category: int) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(_effects[category])
	return ids


## 条件の難度。知らない条件なら -1。
func tier_of(condition: String) -> int:
	return tier_of_in(_conditions, condition)


## 効果が母集団にあるか（初期刻印の専用弱効果は含まない）。
func has_effect(effect: String) -> bool:
	for group in _effects:
		if (group as Array).has(effect):
			return true
	return false


## 色を指定する条件か（同調）。
func needs_color(condition: String) -> bool:
	return _color_conditions.has(condition)


static func tier_of_in(conditions: Array, condition: String) -> int:
	for tier in conditions.size():
		if (conditions[tier] as Array).has(condition):
			return tier
	return -1
