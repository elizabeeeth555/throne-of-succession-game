# Godot 4 GDScriptの作法

命名・置き場所・テストの正本は[GDSCRIPT_CONVENTIONS](../../../../docs/GDSCRIPT_CONVENTIONS.md)。ここは書き方の作法。

## クラスと属性

- スクリプトは`extends Control`などで継承し、公開する型には`class_name`を付ける。ファイルは`snake_case.gd`、`class_name`は**ファイル名のPascalCase**（`title_screen.gd` → `TitleScreen`）。`.tscn`のルートに`script = ExtResource(...)`で付ける。
- `class_name`はプロジェクト全体で一意。Godot組み込みのクラス名（`Node`・`Timer`・`Resource`など）と同名にしない。
- エディタから値を渡すのは`@export`。型はGodot型・enum・`PackedScene`・`Resource`派生。`@export var card_scene: PackedScene`のように型を付ける。コードに数値を直書きするより`@export`かThemeに出す。
- 独自の`Resource`派生は`class_name`を付けると`.tres`として保存できる（C#の`[GlobalClass]`相当）。
- **型注釈を付ける**（引数・戻り値・変数）。`var count: int = 0`、`func bind(card: CardInstance) -> void:`。推論できる場合は`:=`もよい。
- インデントは**タブ**（`.editorconfig`）。

## ノード参照

- シーン内のノードは`@onready var _button: Button = %EndTurnButton`（シーン内一意名`%`）で取る。パス文字列の深い階層（`$A/B/C`）に依存しない。
- `@onready`は`_ready()`の直前に解決される。それ以前（`_init()`・`add_child`前）にノードへ触らない。`Instantiate`した部品へ値を渡す順序は[ui-construction](ui-construction.md)。
- ノードが無い・型が違う場合、`%Name`は実行時にエラーを出す。ノード名を変える編集をしたら、参照側（`%Name`）も合わせ、`tools/verify_load.sh`で画面が開けることを確認する。
- `get_node_or_null`は、あってもなくてもよいノードにだけ使う。必須のノードは`%`で取り、`null`を黙って受け流さない。

## シグナル

- 宣言：`signal card_played(index: int)`（名前は`snake_case`、過去形か要求。`new_run_requested`）。引数には型を付ける。
- 接続（Callable）：`button.pressed.connect(_on_pressed)`。解除：`button.pressed.disconnect(_on_pressed)`。`queue_free`される側が接続元なら解除は不要。長寿命のノードへ短寿命のノードが接続するときは`_exit_tree()`で解除する。
- 発火：`card_played.emit(index)`。
- **子→親はシグナル、親→子は呼び出し（メソッド・プロパティ）。** 子が親を`get_parent()`で辿らない。
- ラムダを接続するときは、解除できないことを承知で使う（寿命が同じノード同士に限る）。
- 遅延実行：`_remove_self.call_deferred()`。押されたボタン自身を消す処理などは遅らせる。
- 組み込みシグナル（`pressed`など）と同名のシグナルを自作しない。独自シグナルが要る場合は`card_selected`のように別名にする。

## 非同期

- `await get_tree().create_timer(0.3).timeout`。`yield`は使わない。
- 非同期処理の途中でノードが破棄され得るなら、`await`の後に`is_instance_valid(self)`を確認する。

## Godot 3系APIの禁止

| 使わない（Godot 3系） | 使う（Godot 4） |
|---|---|
| `instance()` | `instantiate()` |
| `connect("sig", obj, "method")`（文字列接続） | `node.sig.connect(callable)` |
| `yield(...)` | `await ...` |
| `onready var x = $Node` | `@onready var x: Node = %Node` |
| `export var` / `export(int) var` | `@export var x: int` |
| `tool` | `@tool` |
| `Tween`ノードを`new`して`interpolate_property` | `create_tween().tween_property(...)` |
| `rect_position` / `rect_size` | `position` / `size` |
| `rect_min_size` | `custom_minimum_size` |
| `margin_left`等 | `offset_left`等（またはコンテナ・アンカー） |
| `add_stylebox_override`等 | `add_theme_stylebox_override`（※コードでの上書き自体を原則禁止。[ui-construction](ui-construction.md)） |
| `KinematicBody` / `Spatial` / `PoolStringArray` | `CharacterBody` / `Node3D` / `PackedStringArray` |
| `OS.get_ticks_msec()`等の旧OS API | `Time.get_ticks_msec()` |
| `ToolButton` | `Button`（flat） |
| `set_anchors_preset`を毎回の配置手段にする | シーンで設定する |
| `setget` | `var x: int: set(value): ...` |
| `PoolByteArray`等 | `PackedByteArray`等 |

迷ったら、Godot 4.xの公式ドキュメント（GDScript）で確認する。ネットのサンプルにはGodot 3系が多い。上の表で置き換える。

## core／contentのGDScript

- `game/core/`・`game/content/`は`RefCounted`か`Resource`派生で書く。`Node`・シーン・`Input`・`get_tree()`に依存しない。乱数・時刻は外から渡す（`RandomNumberGenerator`を引数で受ける）。
- テストは`extends GutTest`。ルールの検証でGodotのシーンを開かない。

## アンカーとコンテナの使い分け

- **コンテナ（`HBoxContainer`・`VBoxContainer`・`GridContainer`・`MarginContainer`・`CenterContainer`・`PanelContainer`・`ScrollContainer`・`FlowContainer`）が既定。** 子の位置とサイズは親が決める。コンテナの子に`position`／`size`を設定しても上書きされる。
- **アンカー**は、親の端・中央・全面に張り付ける場合（画面全面の背景、右上固定のメニューボタン、モーダルの暗幕など）に使う。プリセット（`layout_mode = 3`＋`anchors_preset`）をエディタで選ぶ。
- 画面の基準は1366×768（`project.godot`の`stretch mode=canvas_items`・`aspect=keep`）。座標の直書きで合わせない。
- 最小サイズは`custom_minimum_size`（シーン側）で与える。大きさの比率は`size_flags_stretch_ratio`。
- 重ねる（オーバーレイ）ときだけ、同じ親に複数の子を置く。親が`Control`ならアンカーで全面に張る。
