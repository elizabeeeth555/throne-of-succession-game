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
