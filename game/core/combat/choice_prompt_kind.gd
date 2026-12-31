class_name ChoicePromptKind
extends RefCounted
## 使用の前に選ばせる選択の種類。表示の文は画面の側（GameText）が種類から作る。

enum {
	## 点火：次のカードの支払いに使った赤のうち、返却する1個。
	RETURN_PAID_RED,
	## 剥奪：敵のマナプールのうち、破壊する1個。
	DESTROY_ENEMY_POOL_MANA,
	## 再編：袋から提示された候補のうち、通常色へ変える1個と、その色。
	REORGANIZE_BAG_MANA,
	## 調律：色を変える未使用の実マナ1個と、その色（特殊強化では、さらに引く色）。
	RETUNE_MANA,
	## 還流（刻印）：次のカードの支払いに使った実マナのうち、返却する1個。
	RETURN_PAID_MANA,
	## 整列（M4-SIM-002）：デッキの上N枚の並べる順。
	REORDER_DECK_TOP,
	## 底送り（M4-SIM-002）：デッキの底へ送る使用済みの1枚。
	SEND_USED_TO_BOTTOM,
	## サーチ（M4-SIM-002）：デッキから手札へ入れるカード。
	SEARCH_DECK,
}
