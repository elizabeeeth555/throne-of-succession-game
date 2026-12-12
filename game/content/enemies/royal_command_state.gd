class_name RoyalCommandState
extends RefCounted
## 王の号令の、持ち主の今の自ターンでの状態（表示用）。

enum {
	## この自ターンにまだ防御カードを使っていない。
	WAITING,
	## 防御カードを使った後で、次の攻撃カードで発動する。
	READY,
	## この自ターンに発動した（1自ターン1回）。
	TRIGGERED,
}
