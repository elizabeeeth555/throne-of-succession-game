class_name CombatantTrait
extends RefCounted
## 陣営の特性。カード・固有行動とは別に陣営が戦闘中ずっと持ち、決まった時点で誘発する。
## 定義と同じく不変で、戦闘中の状態を持たない。誘発の条件はターン内の履歴（TurnRecord）などの陣営の状態から判定する。
## 具体的な特性は戦闘の共通土台には置かず、呼び出し側（敵の定義・テスト）が派生して実装する。


## 戦闘の開始時（先手の自ターンが始まる前）に、持ち主について呼ぶ。戦闘開始時だけの状態（最初のバリア・戦闘の間続く待機効果）を置く。
func on_battle_start(_context: TraitContext) -> void:
	pass


## 持ち主がカード・固有行動を使い、本体と強化マナの段を解決し終えた後の「カード使用後の誘発」の段で呼ぶ。
## 使った記録は既に持ち主のターン内の履歴の最後にある。決着していれば呼ばない。
## 状態は context を通してだけ変え、変えたら（誘発したら）その使用の記録に残る（PlayRecord.triggered）。
func on_after_play(_usage: Usage, _context: TraitContext) -> void:
	pass
