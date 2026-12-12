class_name RunOutcome
extends RefCounted
## ランの終わり方。

enum {
	## 王を撃破し、英雄が生存した。
	VICTORY,
	## 英雄のHPが0になった。
	DEFEAT,
	## 英雄と敵のHPがどちらも0になった（相打ち）。敗北として扱う。
	MUTUAL_DEFEAT,
	## 自発的に終えた。
	RETIRED,
}
