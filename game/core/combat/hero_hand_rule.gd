class_name HeroHandRule
extends RefCounted
## 英雄の手札（使えるもの）を戦闘中に入れ替える規則の土台。本編の戦闘は規則を持たず、手札は戦闘中変わらない。
## 戦闘シミュレーションの回数制などが派生して使う。戦闘の進め役（BattleSession）が、英雄の使用の後と、英雄の自ターン開始の後に呼ぶ。
## 規則は戦闘ごとの状態を持ってよいので、戦闘ごとに新しく作る。


## 戦闘が始まった直後（英雄の1ターン目の開始の後）。
func on_battle_started(_battle: Battle) -> void:
	pass


## 英雄が key のカードを使った直後（key は手札の個体ID）。
func on_hero_played(_battle: Battle, _key: Variant) -> void:
	pass


## 英雄の自ターンが始まった後（2ターン目以降）。
func on_hero_turn_started(_battle: Battle) -> void:
	pass


## 英雄が自ターンを終えた直後（敵の自ターンが始まる前）。
func on_hero_turn_ended(_battle: Battle) -> void:
	pass
