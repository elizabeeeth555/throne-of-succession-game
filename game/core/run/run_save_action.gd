class_name RunSaveAction
extends RefCounted
## ランの今の段階で、保存データ（端末内1枠）をどうするか。

enum {
	## 保存地点にいるので、今の状態で上書きする。
	WRITE,
	## 保存地点ではない（イベント中）。前の保存地点のまま触らない。
	KEEP,
	## ランが終わったので削除する。
	DELETE,
}
