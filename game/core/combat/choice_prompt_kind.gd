class_name ChoicePromptKind
extends RefCounted
## 使用の前に選ばせる選択の種類。表示の文は画面の側（GameText）が種類から作る。

enum {
	## 点火：次のカードの支払いに使った赤のうち、返却する1個。
	RETURN_PAID_RED,
	## 剥奪：敵のマナプールのうち、破壊する1個。
	DESTROY_ENEMY_POOL_MANA,
}
