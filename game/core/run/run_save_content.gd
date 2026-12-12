class_name RunSaveContent
extends RefCounted
## 保存データの照合先：保存データの中のIDが今のゲームの中身にあるか。
## ないIDのまま再開すると、表示や戦闘の開始で定義を引けずに止まるため、読む時点で確かめる。

## 敵の候補（マップの敵・確定した敵の照合に使う）。
var encounters: EncounterTable
## カードの種類ID（String）が定義にあるか（Callable(String) -> bool）。
var is_known_card: Callable
## 刻印の条件・効果が定義にあるか（Callable(Inscription) -> bool）。
var is_known_inscription: Callable


func _init(p_encounters: EncounterTable = null, p_is_known_card: Callable = Callable(), p_is_known_inscription: Callable = Callable()) -> void:
	encounters = p_encounters
	is_known_card = p_is_known_card
	is_known_inscription = p_is_known_inscription
