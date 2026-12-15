class_name PendingEffectKeys
extends RefCounted
## カードが付ける待機効果の識別キー（同名の待機効果の「名前」）。カードIDとは別に、効果ごとに手で付ける。

## 基本補助：次のカードの正のダメージ・バリアに加算する。
const BASIC_SUPPORT: String = "basic_support"
## 増幅：次の正の直接ダメージの基礎値に倍率をかける。基本補助とは別名。
const AMPLIFY: String = "amplify"
## 受け流し：直後の相手ターンの直接攻撃を監視する。
const PARRY_WATCH: String = "parry_watch"
## 受け流しの2段目：次の自ターンの追加抽選の権利。監視とは別の効果として、同名の判定に含めない。
const PARRY_EXTRA_DRAW: String = "parry_extra_draw"
## 点火：次のカードの支払いに使った赤1個を返却する。
const IGNITE: String = "ignite"
## 結界展延：直後の敵ターン終了時の残バリアを、次の自ターンへ持ち越す。
const BARRIER_CARRY: String = "barrier_carry"
## 迎撃：直後の相手ターンに吸収した分を、敵のバリアを無視して反撃する（累計上限つき）。
const INTERCEPT: String = "intercept"
## 残心：迎撃の残りの反撃量を、次の自ターンの最初の正の直接ダメージへの加算に引き継ぐ。
const ZANSHIN: String = "zanshin"
## 残心の2段目：次の自ターンの最初の正の直接ダメージへの加算。残心とは別の効果として、同名の判定に含めない。
const ZANSHIN_BONUS: String = "zanshin_bonus"
## 戦火：自ターン中、以後の攻撃カードの直接ダメージに加算する。
const WARFIRE: String = "warfire"
## 鏡界：直後の敵ターンの最初の直接攻撃を完全に無効にして、その量を保存する。
const MIRROR_REALM: String = "mirror_realm"
## 鏡界の2段目：保存した量を、次の自ターンの最初の攻撃カードのダメージへ加算する。鏡界とは別の効果として、同名の判定に含めない。
const MIRROR_SAVED: String = "mirror_saved"
## 守護の誓い：自ターン中、以後に別のカードを使うごとにバリアを得る。
const GUARDIAN_OATH: String = "guardian_oath"
## 反照の鎧（黒玻璃の近衛）：英雄の自ターン最初の攻撃カードの直接ダメージを無効にする。戦闘の間続く。
const REFLECTIVE_ARMOR: String = "reflective_armor"
## 反照（黒玻璃の近衛）：鎧が無効にした合計を持ち、次の敵ターンの最初の攻撃に加算する。
const REFLECTION: String = "reflection"
## 砕鐘の儀の状態（灰鐘の司祭）：蓄力と、今のバリア付与で削られたバリアの累計。戦闘の間続く。
const BELL_RITUAL: String = "bell_ritual"

## 刻印の増強：次のカードの正のダメージ・バリアに加算する。基本補助とは別名。
const INSCRIPTION_EMPOWER: String = "inscription_empower"
## 刻印の初期の専用弱効果（技）：次のカードの正のダメージ・バリアに1加算する。
const INSCRIPTION_STARTER_BONUS: String = "inscription_starter_bonus"
## 刻印の彩換：次のカードの支払いで、実マナ1個を任意の色として払える。
const INSCRIPTION_RECOLOR: String = "inscription_recolor"
## 刻印の穿孔：次の攻撃カードの直接ダメージのうち最大5を貫通させる。
const INSCRIPTION_PIERCE: String = "inscription_pierce"
## 刻印の牽制（敵に付く）：次の敵ターン中、敵の各攻撃ダメージを減らす。
const INSCRIPTION_RESTRAIN: String = "inscription_restrain"
## 刻印の還流：次のカードの支払いに使った実マナ1個を選んで返却する。
const INSCRIPTION_REFLUX: String = "inscription_reflux"
