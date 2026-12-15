class_name BombardEffect
extends CardEffect
## 爆撃：相手の現在の袋の、爆弾でない1個を一様ランダムに爆弾へ置き換える（予約袋は対象外。位置は保ち、再シャッフルしない）。
## 爆弾は抽選時に抽選枠1個を消費して爆発し、通常5（強化後は8）ダメージ（バリアが先に軽減。直接攻撃ではない）。
## 置き換える個体がない、または相手の爆弾が同時保有の上限（2個）に達しているときは使用不可。

func find_error(usage: Usage) -> String:
	if usage.choice != null:
		return "選択を受け付けません。"
	return usage.opponent.bag.bomb_placement_error()


func resolve(usage: Usage, context: EffectContext) -> void:
	context.place_bomb_in_opponent_bag(usage.used.is_upgraded)
