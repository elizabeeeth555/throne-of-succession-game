# Godot 4 C#の作法

## クラスと属性

- スクリプトは`public partial class Xxx : Control`。**クラス名＝ファイル名**。`.tscn`のルートに`script = ExtResource(...)`で付ける。
- エディタから値を渡すのは`[Export]`。型はGodot型・enum・`PackedScene`・`Resource`派生。`[Export] private PackedScene _cardScene = null!;`のように書く。コードに数値を直書きするより`[Export]`かThemeに出す。
- 独自の`Resource`派生は`[GlobalClass]`を付け、`.tres`として保存できるようにする。

## ノード参照

- シーン内のノードは`GetNode<T>("%UniqueName")`（シーン内一意名）で取る。パス文字列の深い階層（`"A/B/C"`）に依存しない。`_Ready()`で1回取り、フィールドに持つ。
- `_Ready()`の前にノードに触らない。`Create()`のような静的ファクトリは、シーンを`Instantiate()`し、必要な値を渡して返す形にする。
- `GetNode<T>`は、ノードが無い・型が違う場合にエラーログを出して`null`を返し、例外では止まらない。`_Ready()`で取った直後に`null`を検査し、原因（ノード名・型）を明示して落とす（例：`?? throw new InvalidOperationException(...)`）。

## シグナル

- 宣言：`[Signal] public delegate void CardPlayedEventHandler(int index);`（名前は`〜EventHandler`で終える。`CardPlayed`として使える）。
- 接続（C#イベント構文）：`button.Pressed += OnPressed;`。解除：`-=`。`QueueFree`される側が接続元なら解除は不要。長寿命のノードへ短寿命のノードが接続するときは`_ExitTree()`で解除する。
- 発火：`EmitSignal(SignalName.CardPlayed, index);`。
- **子→親はシグナル、親→子は呼び出し（メソッド・プロパティ）。** 子が親を`GetParent()`で辿らない。
- ラムダを接続するときは、解除できないことを承知で使う（寿命が同じノード同士に限る）。
- 遅延実行：`Callable.From(Method).CallDeferred()`。押されたボタン自身を消す処理などは遅らせる。

## 非同期

- `await ToSignal(GetTree().CreateTimer(0.3), SceneTreeTimer.SignalName.Timeout);`。`yield`は使わない。
- 非同期処理の途中でノードが破棄され得るなら、`IsInstanceValid(this)`を確認する。

## Godot 3系APIの禁止

| 使わない（Godot 3系） | 使う（Godot 4） |
|---|---|
| `instance()` | `Instantiate()` |
| `connect("sig", obj, "method")`（文字列接続） | `node.Signal += handler` |
| `yield(...)` | `await ToSignal(...)` |
| `Tween`ノードを`new`して`InterpolateProperty` | `CreateTween().TweenProperty(...)` |
| `rect_position` / `RectPosition` / `rect_size` / `RectSize` | `Position` / `Size` |
| `rect_min_size` | `CustomMinimumSize` |
| `margin_left`等 / `MarginLeft` | `OffsetLeft`等（またはコンテナ・アンカー） |
| `add_stylebox_override`等 | `AddThemeStyleboxOverride`（※コードでの上書き自体を原則禁止。[ui-construction](ui-construction.md)） |
| `KinematicBody` / `Spatial` / `PoolStringArray` | `CharacterBody` / `Node3D` / `string[]`・`PackedStringArray` |
| `OS.GetTicksMsec()`等の旧OS API | `Time.GetTicksMsec()` |
| `onready` / `export`（GDScript構文） | `_Ready()` / `[Export]` |
| `ToolButton` | `Button`（flat） |
| `Control.SetAnchorsPreset`を毎回の配置手段にする | シーンで設定する |

迷ったら、Godot 4.7の公式ドキュメント（C#タブ）で確認する。GDScriptのサンプルを写すときは、上の表でC#向けに置き換える。

## アンカーとコンテナの使い分け

- **コンテナ（`HBoxContainer`・`VBoxContainer`・`GridContainer`・`MarginContainer`・`CenterContainer`・`PanelContainer`・`ScrollContainer`・`FlowContainer`）が既定。** 子の位置とサイズは親が決める。コンテナの子に`Position`／`Size`を設定しても上書きされる。
- **アンカー**は、親の端・中央・全面に張り付ける場合（画面全面の背景、右上固定のメニューボタン、モーダルの暗幕など）に使う。プリセット（`layout_mode = 3`＋`anchors_preset`）をエディタで選ぶ。
- 画面の基準は1366×768（`project.godot`の`stretch mode=canvas_items`・`aspect=keep`）。座標の直書きで合わせない。
- 最小サイズは`custom_minimum_size`（シーン側）で与える。大きさの比率は`size_flags_stretch_ratio`。
- 重ねる（オーバーレイ）ときだけ、同じ親に複数の子を置く。親が`Control`ならアンカーで全面に張る。
