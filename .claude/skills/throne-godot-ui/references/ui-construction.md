# UI構築規約（全画面シーン方式）

## 役割分担

| 置き場所 | 持つもの |
|---|---|
| `.tscn` | ノードの構成、配置（コンテナ・アンカー・オフセット）、サイズ、Theme・Theme Type Variationの適用、静的な文言（見出しなど）、部品シーンの配置 |
| `.tres` | Theme、StyleBox、フォント、色などの共有Resource。画面をまたぐ見た目は必ずここ |
| GDScript | 状態を画面へ**反映**する（テキスト・可視・無効・選択の更新）、**入力**を受けてcoreの操作を呼ぶ、個数が実行時に決まるノードを**動的生成**する |

## してはいけないこと

1. **コードでControlを大量生成しない。** 固定のレイアウトを`Label.new()`／`Button.new()`／`add_child`で組み立てない。個数が可変の要素（手札・マップのマス・一覧の行）だけ、部品シーンを`instantiate()`して追加する。
2. **配置値をコードで上書きしない。** `position`・`size`・`offset_*`・`custom_minimum_size`・`add_theme_*_override`・`set_anchors_preset`で見た目を決めない。ユーザーがエディタで調整した値が実行時に潰れ、調整が効かなくなる。例外は、実行時の値でしか決まらない座標（ドラッグ中の位置、マップ上の線の端点など）に限り、PRに理由を書く。
3. **色・フォントサイズ・余白をGDScriptに直書きしない。** `Color("#...")`や数値のリテラルを置かない。Themeの色・定数、Theme Type Variation（例：`PrimaryButton`）を使う。状態による見た目の違い（選択・無効・使用済み）は、Themeのstate（`disabled`など）か、Variationの付け替え（`theme_type_variation = &"SelectedCard"`）で出す。
4. **画面全体の全消去・再構築をしない。** 「全子ノードを`queue_free()`して作り直す」を状態変更のたびに行わない。ノードは作ったら保持し、`text`・`visible`・`disabled`だけを更新する。個数が変わる一覧だけ、増減した要素を追加・削除する（キーで対応づける）。
5. **コード生成UIとシーンUIを同じ画面に混在させない。** 画面単位で完全に移す。移行途中の画面を残す場合は、画面ごとに「旧（コード）／新（シーン）」のどちらかに決め、`docs/UI_CURRENT_SCREENS.md`の移行状況を更新する。移行期間中は、C#とGDScriptも1画面に混在させない。

## 画面のGDScriptの形

```gdscript
class_name TitleScreen
extends Control

## 新しいランの開始を求める。
signal new_run_requested

@onready var _resume_button: Button = %ResumeButton
@onready var _new_run_button: Button = %NewRunButton


func _ready() -> void:
	_new_run_button.pressed.connect(func() -> void: new_run_requested.emit())


## 状態を反映する。ノードは作り直さない。
func show_state(state: TitleViewState) -> void:
	_resume_button.disabled = not state.can_resume
```

- 画面は**表示用の状態（ViewState）を受け取って反映する**メソッドと、**操作を知らせるシグナル**だけを公開する。ルールの判断・coreの直接操作は、画面を束ねる側（`Main`など）が行う。
- メソッド名で`show`など組み込みの`Control`メソッドを上書きしない（`show_state`のように別名にする）。
- 画面の切り替えは、親が画面シーンを`instantiate()`して差し替える（画面内の部分書き換えではない）。

## 動的生成の作法

- 部品シーンは`@export var part_scene: PackedScene`か`preload`で持ち、`instantiate()`する。生成した部品には、データを渡す`bind(...)`／`setup(...)`を持たせ、見た目はシーン側に任せる。型付きで受けるときは`var view := part_scene.instantiate() as CardView`。
- 一覧の更新は「既存の部品を再利用して`bind`し直す」「足りなければ追加」「余れば`queue_free()`」。全消去はしない。
- 順序制約：`@onready`でノードを取る部品は、`add_child`で木に入るまで`null`。`instantiate()` → `add_child` → `bind(...)`の順にする。`add_child`前に値を渡したい場合は、`bind`で値だけ保持して`_ready()`で反映するか、`is_node_ready()`を見て遅延反映する。
- 一覧のコンテナ（`HBoxContainer`など）はシーンに置き、GDScriptはその子の出し入れだけする。

## 確認

- 見た目はGodotエディタ／実行でしか確認できない。Godotが無い環境では、ノード構成・Theme適用・接続の整合を読んで確認し、**目視未確認**とPRに明記する。
- Godotがある環境では、`tools/verify_load.sh`でロード検証、`tools/capture.sh`でスクショ（[process](../../../../docs/workflow/process.md)「Godot検証層」）。
- `.tscn`を手書きするときは、`[gd_scene load_steps=N format=3]`・`[ext_resource ...]`・`[node ...]`の形を既存ファイル（`game/Main.tscn`）に合わせる。`uid`は省略してよい（エディタが付与する）。エディタで開いて保存すると整形し直される前提で、差分の揺れを許容する。
