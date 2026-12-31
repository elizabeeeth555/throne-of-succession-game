class_name CardEffect
extends RefCounted
## カード・固有行動の効果。定義と同じく不変で、戦闘中の状態を持たない（状態は陣営の側に置く）。
## 具体的な効果は戦闘の共通土台には置かず、呼び出し側（カタログ・敵の定義・テスト）が派生して実装する。
## 固有の選択（Usage.choice）と、ランダムな候補（Usage.candidates の要素）は、値で比べられる値（数・文字列・配列・辞書）にする。


## 共通の判定（枠の数・重複・存在・使用制限・色）を通った使用について、このカード・固有行動に固有の合法性を判定する。状態は変えない。
## 固有の選択の検証もここで行い、選択を受け付けない効果は、選択が付いていたら不正とする。
## 使えるなら空文字、使えないならその理由を返す。
func find_error(_usage: Usage) -> String:
	return ""


## 合法と確定して支払いを済ませた使用について、本体の効果を解決する。
func resolve(_usage: Usage, _context: EffectContext) -> void:
	pass


## ランダムな候補を提示してから選ばせる効果か。候補は、合法性の判定・提示では戦闘の乱数の状態を写した別の乱数で作り、戦闘の乱数を進めない。
## 使用を確定したときは、支払いの確定の直前に戦闘の乱数で作り直す。同じ状態から同じ順に消費するので、提示と同じ候補になる。
func is_candidate_effect() -> bool:
	return false


## 候補を作る（is_candidate_effect が true の効果だけ）。乱数は random だけから引き、状態は変えない。
## 同じ状態・同じ乱数の状態からは同じ候補を返す。固有の選択（Usage.choice）によって候補を変えない。
func create_candidates(_usage: Usage, _random: RandomSource) -> Array:
	return []


## このカードが求める選択。選択が要らなければ null。選択は PlayRequest.choice に、選択肢の実マナのIDで入れる。
## 状態は変えない。同じ状態からは同じ選択肢を返す。
func choice_prompt(_usage: Usage) -> ChoicePrompt:
	return null


## 印字コストに加えて、任意の実マナを追加で支払えるか（PlayRequest.extra_payment）。
func allows_extra_payment() -> bool:
	return false


## 待機効果を付ける効果か（付ける待機効果のキーを宣言する効果）。同名の待機効果が残っている間の扱いは、この宣言をもとに合法性の判定1か所で決める。
func declares_pending_effect() -> bool:
	return false


## 本体の解決で付ける待機効果のキー。解決で付けられるのは、このキーの待機効果だけ（declares_pending_effect が true の効果だけ）。
func pending_effect_key() -> String:
	return ""


## マナの代わりに払える代償の方式（SubstitutePayment）。認めなければ NONE（既定）。
## 認めると、印字コストの各枠を、マナの代わりにバリア2・ライフ2で払える（M4-SIM-002 の結界代償・ライフ代替）。
func substitute_payment() -> int:
	return SubstitutePayment.NONE


## 今の状態での印字コスト（既定は印字コストそのまま）。HPなどで枠が減るカード（M4-SIM-002 の渇望撃）が差し替える。
## 状態は変えない。user は使う陣営の状態。
func cost_for(base: Array[int], _user: Combatant) -> Array[int]:
	return base


## 使い切りか。使い切りのカードは、使うと手札の入れ替え規則（HeroHandRule）が使用済みにもデッキにも戻さず戦闘から外す。
func exhausts_on_use() -> bool:
	return false


## 即時効果（ダメージ・バリア・抽選など）を持つか。持たない（待機効果だけの）効果は、同名の待機効果が残っている間は使えない。
## 持つ効果は使え、即時効果だけを解決する（待機効果は付けない）。
func has_immediate_effect() -> bool:
	return true


# --- 列の操作の受け手（M4-SIM-002 の循環制。受け手の効果は、デッキにあるカード自身の効果が引き受ける） ---

## このカードがデッキで転位したとき（入替・整列・底送り・再演で位置が変わった、またはデッキに入った）の反応。
func on_shifted(_context: ColumnReceiverContext, _card: Playable) -> void:
	pass


## このカードが使用済みからデッキへ戻ったとき（底送り・再演）の反応。
func on_returned_from_used(_context: ColumnReceiverContext, _card: Playable) -> void:
	pass


## このカードがデッキトップから外れたとき（操作の後もデッキに残っていてトップでなくなった）の反応。
func on_left_deck_top(_context: ColumnReceiverContext, _card: Playable) -> void:
	pass


## 手札にある間に追加抽選があったら、そのターンコスト0で使えるか。
func frees_after_extra_draw() -> bool:
	return false


## ターン開始時にデッキトップなら、そのターンコスト0で使えるか。
func frees_when_top_at_turn_start() -> bool:
	return false
