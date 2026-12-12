class_name SaveContent
extends RefCounted
## 保存データを読むときの照合先：今のゲームの中身の敵の候補・カードの定義・刻印の文。

static var _current: RunSaveContent = null


static func current() -> RunSaveContent:
	if _current == null:
		_current = RunSaveContent.new(EnemyRoster.encounters, CardCatalog.contains, InscriptionText.can_describe)
	return _current
