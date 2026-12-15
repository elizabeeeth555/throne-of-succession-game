class_name MapLinkLayer
extends Control
## マスをつなぐ線の層。線の始点・終点と種類は画面（MapScreen）が状態から決めて渡し、ここは描くだけ。
## 線の色と太さは MapScreen.tscn のこのノードのプロパティで決める（エディタで調整できる）。
## マスの数だけ線が決まる動的な図形なので、部品シーンの並びではなく1つの層で描く。

## 線の種類。
enum Kind {
	## 通った線。
	ROUTE,
	## 現在地から今選べるマスへの線。
	CHOICE,
	## まだ通っていない、閉じていない線。
	OPEN,
	## 通過済みの分岐や閉じたマスへの線。
	CLOSED,
}

@export var route_color: Color = Color.WHITE
@export var route_width: float = 4.0
@export var choice_color: Color = Color.WHITE
@export var choice_width: float = 3.0
@export var open_color: Color = Color.WHITE
@export var open_width: float = 2.0
@export var closed_color: Color = Color.WHITE
@export var closed_width: float = 2.0

# 要素は {"from": Vector2, "to": Vector2, "kind": Kind}。
var _links: Array[Dictionary] = []


func set_links(links: Array[Dictionary]) -> void:
	_links = links
	queue_redraw()


func _draw() -> void:
	for link in _links:
		var color: Color = open_color
		var width: float = open_width
		match link["kind"]:
			Kind.ROUTE:
				color = route_color
				width = route_width
			Kind.CHOICE:
				color = choice_color
				width = choice_width
			Kind.CLOSED:
				color = closed_color
				width = closed_width
		draw_line(link["from"], link["to"], color, width, true)
