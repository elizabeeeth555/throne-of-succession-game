class_name SaveContent
extends RefCounted
## 保存データを読むときの照合先：今のゲームの中身の敵の候補・カードの定義・刻印の文。

static var _current: RunSaveContent = null


static func current() -> RunSaveContent:
	if _current == null:
		_current = RunSaveContent.new(EnemyRoster.encounters, CardCatalog.contains, _is_known_inscription)
	return _current


## 保存された刻印を受け入れるか：文を持ち、戦闘で働く定義も作れる条件・効果であること。
static func _is_known_inscription(inscription: Inscription) -> bool:
	return InscriptionText.can_describe(inscription) and InscriptionCatalog.is_known(inscription)
