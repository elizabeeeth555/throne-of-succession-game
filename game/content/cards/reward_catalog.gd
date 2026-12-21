class_name RewardCatalog
extends RefCounted
## 報酬・カード獲得の候補にするカード（M4-REWARD-001）：流派ごとの通常カードと、全流派のレアカード。
## 初期専用の3種（基本攻撃・基本防御・基本補助）は候補にしない。レアは M4-CARD-002 のうち、カタログにあるもの。

## 通常カードのうち、候補にしない初期専用の3種。
static var _initial_only: Array[String] = [CardCatalog.basic_attack.id, CardCatalog.basic_defense.id, CardCatalog.basic_support.id]
## レアカード（カタログの定義順）。
static var _rares: Array[String] = [CardCatalog.tenjin.id, CardCatalog.warfire.id, CardCatalog.mirror_realm.id, CardCatalog.guardian_oath.id, CardCatalog.tune.id, CardCatalog.three_colors.id]

static var _pool: RewardPool = null


## カード候補の母集団。流派ごとの通常カードはカタログの定義順。
static func pool() -> RewardPool:
	if _pool == null:
		var commons: Dictionary = {}
		for style in [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]:
			var ids: Array[String] = []
			for definition in CardCatalog.all():
				if definition.style == style and not _rares.has(definition.id) and not _initial_only.has(definition.id):
					ids.append(definition.id)
			commons[style] = ids
		_pool = RewardPool.create(commons, _rares)
	return _pool


## レアカードか（M4-CARD-002）。
static func is_rare(id: String) -> bool:
	return _rares.has(id)


## 初期専用の基本カード（基本攻撃・基本防御・基本補助）か。
static func is_basic(id: String) -> bool:
	return _initial_only.has(id)
