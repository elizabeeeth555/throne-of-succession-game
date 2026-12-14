class_name AssetIds
extends RefCounted
## 素材を引くID。既存のID（敵ID・カードの種類ID）から作り、表示名はIDにしない。
## 対応づけ（IDから素材ファイルへ）は AssetLibrary に置く。

## 効果音：カードを使った。
const CARD_PLAYED_SE: String = "se.card_played"
## 効果音：自ターンを終えた。
const TURN_ENDED_SE: String = "se.turn_ended"
## 効果音：敵が行動した。
const ENEMY_ACTED_SE: String = "se.enemy_acted"
## 効果音：決着した。
const BATTLE_ENDED_SE: String = "se.battle_ended"
## 戦闘の曲。
const BATTLE_BGM: String = "bgm.battle"


## 敵の立ち絵。
static func portrait(enemy: String) -> String:
	return "portrait.%s" % enemy


## 英雄の立ち絵（容姿のキーごと）。
static func hero_portrait(appearance: String) -> String:
	return "portrait.%s" % appearance


## カード絵（種類ごと。強化しても同じ絵）。
static func card_art(card: String) -> String:
	return "card.%s" % card
