class_name RunPhase
extends RefCounted
## ランの今の段階。画面はこの段階を見て遷移先を決める。保存形式では名前（"Map"など）で書く。

enum {
	## マップで次のマスを選ぶ。
	MAP,
	## 戦闘のマスに入り、戦闘の開始を待つ（敵と戦闘の種は確定済み）。結果は RunState.finish_battle で反映する。
	BATTLE,
	## 戦闘以外のマス（イベント・施設）に入っている。終えたら RunState.finish_event でマップへ戻る。
	EVENT,
	## 通常戦・エリート戦に勝って、カード候補から獲得するか見送るのを待つ（RunState.reward_offer）。獲得か見送りでマップへ戻る。保存地点ではない。
	REWARD,
	## ランが終わった（RunState.outcome）。以後の操作は受け付けない。
	ENDED,
}

const NAMES: Array[String] = ["Map", "Battle", "Event", "Reward", "Ended"]


static func is_defined(value: int) -> bool:
	return value >= MAP and value <= ENDED


static func to_name(value: int) -> String:
	return NAMES[value]


## 名前から値へ。知らない名前なら -1。
static func from_name(text: String) -> int:
	return NAMES.find(text)
