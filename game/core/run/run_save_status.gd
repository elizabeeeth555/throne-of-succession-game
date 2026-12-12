class_name RunSaveStatus
extends RefCounted
## 保存データを読んだ結果の種類。

enum {
	## 読めた。RunSaveLoad.run から再開できる。
	LOADED,
	## この形式として読めない、必須項目が欠ける、または値がランの状態として成り立たない。続きからは再開できない。
	CORRUPT,
	## 形式の版が今の版と違う。続きからは再開できない。
	VERSION_MISMATCH,
}
