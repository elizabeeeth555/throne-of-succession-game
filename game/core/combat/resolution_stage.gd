class_name ResolutionStage
extends RefCounted
## カード・固有行動1回の使用を解決する段。この順に進め、勝敗が決まったら以降の段に進まない。

enum {
	## 支払い確定。
	PAYMENT,
	## カード本体・固有行動の本体。
	CARD_BODY,
	## 使用した強化マナを支払い順に解決する。
	ENHANCED_MANA,
	## カード使用後の誘発。
	AFTER_PLAY_TRIGGERS,
	## 刻印の判定・解決。
	INSCRIPTIONS,
}
