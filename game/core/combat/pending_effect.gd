class_name PendingEffect
extends RefCounted
## 待機効果。持ち主の陣営（Combatant.pending_effects）に付き、期限（expiry）か消費で取り除かれる。
## 付いたあとに中身を書き換えない値として扱う。具体的な待機効果は戦闘の共通土台には置かず、呼び出し側（カタログ・テスト）が派生して定義する。
## フックは必要な時点だけに絞り、既定ではどれも何もしない。
## 1回の使用の解決中に付いた待機効果は、その使用自身（値の修正・使用による消費・受けたダメージ）には反応しない（「次のカード」は付けたカードを含まない）。


## 識別キー。同じ持ち主には同じキーの待機効果を1つだけ付ける。
## 2段目の待機効果（元の待機効果から引き継がれる効果）は、元とは別のキーにする。
func key() -> String:
	return ""


## 期限（PendingEffectExpiry）。
func expiry() -> int:
	return PendingEffectExpiry.OWNER_NEXT_TURN_START


## 持ち主が出す値（ダメージ・バリア）を修正するか。倍率の段でかけ、加算の段で足す。状態は変えない。
func modify_outgoing(_value: OutgoingValue) -> OutgoingModification:
	return OutgoingModification.none()


## 持ち主がカード・固有行動を使い、その本体を解決し終えたときに、この使用で消費するか。状態は変えない。
func is_consumed_by(_usage: Usage) -> bool:
	return false


## 持ち主がダメージを受けた。決着しなかったダメージだけを、文脈と結果つきで受け取る。
func on_damage_taken(_context: DamageContext, _result: DamageResult, _effect_context: PendingEffectContext) -> void:
	pass


## 持ち主が受けるダメージ1件を、完全に無効にするか（無効化の段）。無効にした量は DamageResult.nullified に入り、バリアもHPも削らない。
## 状態は変えない。無効にしたダメージは、on_damage_taken で受け取って引き継ぐ。
## body はダメージを出したカード・固有行動の本体の使用（本体によらないダメージでは null）。与える側のターン内の履歴を見るために渡す。
func nullifies_damage(_context: DamageContext, _body: Usage = null) -> bool:
	return false


## 持ち主の自ターンが始まるとき、直前の相手ターン終了時のバリアを、この待機効果が持ち越させるか（バリアの持ち越し）。
## 自ターン開始で失効する待機効果（OWNER_NEXT_TURN_START）だけが数えられる。
func carries_barrier() -> bool:
	return false


## 持ち主がカード・固有行動を使い、その本体を解決し終えたときに呼ぶ（この使用で付いた待機効果は呼ばない）。
## is_consumed_by による消費より前に呼ぶ。
func on_play_resolved(_usage: Usage, _effect_context: PendingEffectContext) -> void:
	pass


## 期限が OWNER_TURN_END の待機効果が、持ち主の自ターンの終了で失効する直前に呼ぶ。
func on_owner_turn_ending(_effect_context: PendingEffectContext) -> void:
	pass


## この待機効果が、持ち主の次の使用に求める選択。選択がなければ null。選択は PlayRequest.pending_choices にキーで入れる。
func choice_prompt(_usage: Usage) -> ChoicePrompt:
	return null


## 次の自ターン開始のフックで追加で引くと確定している個数（既定は0）。
## 順列表示の「次回抽選個体」の強調数に足す。自ターン開始で失効する待機効果（OWNER_NEXT_TURN_START）だけが数えられる。
func scheduled_extra_draws() -> int:
	return 0


## 持ち主が次に使うカード・固有行動の支払いで、実マナを何個まで任意の色として払えるか（彩換）。
## 任意の色として払った実マナは、元の面・強化・持ち越しの資格を保ち、払う色だけが変わる（白と同じ扱い）。既定は0。
func payment_wildcards() -> int:
	return 0


## 持ち主の自ターンが始まった。通常の抽選の後に呼ぶ。
func on_owner_turn_started(_effect_context: PendingEffectContext) -> void:
	pass
