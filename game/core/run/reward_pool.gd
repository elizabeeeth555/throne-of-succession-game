class_name RewardPool
extends RefCounted
## カード候補の母集団：流派ごとの通常カードと、全流派のレアカード（種類ID）。具体的なカードはゲームの中身から渡す。
## 初期専用のカードは母集団に含めない。並びは抽選の順序になるので、渡された順を保つ。

var _commons: Dictionary = {}
var _all_commons: Array[String] = []
var _rares: Array[String] = []


## commons は流派（CardStyle）→ 通常カードの種類ID、rares はレアカードの種類ID。
## 種類IDの書式が正しくない・母集団の中で重複している場合は、push_error して null。
static func create(commons: Dictionary, rares: Array[String]) -> RewardPool:
	var pool := RewardPool.new()
	var seen: Dictionary = {}
	for style in commons:
		if not (style is int) or not CardStyle.is_defined(style):
			push_error("候補の流派が正しくありません：%s" % style)
			return null
		var ids: Array[String] = []
		ids.assign(commons[style])
		for id in ids:
			if not CardId.is_valid(id) or seen.has(id):
				push_error("候補のカードの種類IDが正しくないか重複しています：%s" % id)
				return null
			seen[id] = true
		pool._commons[style] = ids
		pool._all_commons.append_array(ids)
	for id in rares:
		if not CardId.is_valid(id) or seen.has(id):
			push_error("候補のレアカードの種類IDが正しくないか重複しています：%s" % id)
			return null
		seen[id] = true
	pool._rares = rares.duplicate()
	return pool


## 指定した流派の通常カード。流派に候補がなければ空。
func commons_of(style: int) -> Array[String]:
	var ids: Array[String] = []
	if _commons.has(style):
		ids.assign(_commons[style])
	return ids


## 全流派の通常カード。
func all_commons() -> Array[String]:
	return _all_commons.duplicate()


## 全流派のレアカード。
func rares() -> Array[String]:
	return _rares.duplicate()
