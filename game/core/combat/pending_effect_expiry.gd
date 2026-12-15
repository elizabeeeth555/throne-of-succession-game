class_name PendingEffectExpiry
extends RefCounted
## 待機効果の期限。

enum {
	## 持ち主の次の自ターン開始で失効する（その自ターン開始のフックは受け取る）。
	OWNER_NEXT_TURN_START,
	## 直後の相手ターンの終了で失効する。
	NEXT_OPPONENT_TURN_END,
	## 持ち主の次の自ターンの終了で失効する（付けた自ターンの終了では失効しない）。
	OWNER_NEXT_TURN_END,
	## 持ち主の自ターンの終了で失効する（付けたその自ターン。終了のフック on_owner_turn_ending を受け取る）。
	OWNER_TURN_END,
	## 失効しない（戦闘の間ずっと付いている。エリートの固有の状態を持つ待機効果が使う）。
	NEVER,
}
