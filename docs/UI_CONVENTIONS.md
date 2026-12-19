# UI_CONVENTIONS — UI方式・命名・置き場所

> **アプリ固有**。UI方式を**全画面シーン方式**に統一する決定（2026-12-11、[Issue #60](https://github.com/elizabeeeth555/throne-of-succession-game/issues/60)）の規約。仕様はSPEC、権限はWORKFLOW、コード品質はCODING_STANDARDSが正本。作法の詳細と判定チェックリストは[プロジェクト専用スキル](../.claude/skills/throne-godot-ui/SKILL.md)。実装・レビューの両方がこの文書とスキルに従う。

## 1. 方針

- 見た目（配置・サイズ・色・フォント・StyleBox）は`.tscn`／`.tres`に置く。GDScriptは**状態の反映・入力・動的生成**だけ。
- コードでControlを大量生成しない。配置値・色・フォントサイズをコードで上書きしない。画面全体を全消去・再構築しない。
- **画面単位で完全移行**する。1画面にコード生成UIとシーンUIを混在させない。移行状況は[UI_CURRENT_SCREENS](UI_CURRENT_SCREENS.md)で追う。
- 微調整（配置・サイズ等）は、ユーザーが画面を見ながらGodotエディタで行う。AIは調整しやすい構造（コンテナ・Theme）を用意し、数値の往復調整はしない。
- 層構成（`core`／`content`／`game`）と依存方向は変えない。UIの移行は`game/`の中で完結させる（[PROJECT](PROJECT.md#godot版の実装方針2026-11-18confirmed2026-12-01godot版向けに改訂2026-12-15gdscript版へ更新)）。

## 2. 置き場所

```
game/
  Main.tscn / main.gd          起動シーン。画面の差し替えを担う
  Screens/                     画面シーン（1画面＝1シーン）
    TitleScreen.tscn
    title_screen.gd
  Parts/                       部品シーン（複数の画面で使う、または繰り返し生成する単位）
    CardView.tscn
    card_view.gd
  Dialogs/                     モーダル（部品の一種。暗幕つき）
    RunMenuDialog.tscn
    run_menu_dialog.gd
  Theme/                       見た目の共有Resource
    MainTheme.tres             プロジェクト既定のTheme（`project.godot`の`gui/theme/custom`で指定）
    Styles/                    StyleBoxなど（例：PanelGold.tres）
    Fonts/                     フォント
  Resources/                   見た目以外の共有Resource（`class_name`付きのResource派生の.tres）
  Media/ Text/ Ui/             素材の引き口・表示用の語・補助（Ui/は、コード構築のモーダルが使う色と部品の組み立てと、繰り返し要素をIDで使い回す`part_sync.gd`と、画面共通の選択強調・解除・無効状態を切り替える`choice_state.gd`）。画面をシーン方式へ移すたびに、不要になったものを整理する
  assets/ui/                   UIの図像素材（例：流派の紋章 emblems/*.svg）。シーンから直接参照し、エディタで差し替えられる
```

- `.gd`は対応する`.tscn`と**同じフォルダ**に置き、名前は`snake_case`にする（`TitleScreen.tscn`と`title_screen.gd`）。`class_name`は`.tscn`と同じ`PascalCase`（[GDSCRIPT_CONVENTIONS](GDSCRIPT_CONVENTIONS.md) §3）。
- シーン方式へ移行する前の画面（コード生成）は`game/Screens/`に`.gd`だけで存在する。移行時に同名の`.tscn`を追加し、`.gd`を状態反映・入力だけに縮める。
- 新しいフォルダが必要になったら、この表を更新する。

## 3. 命名

| 対象 | 規則 | 例 |
|---|---|---|
| 画面シーン／スクリプト | `PascalCase`＋`Screen`。ファイル名＝クラス名 | `BattleScreen.tscn` |
| 部品シーン／スクリプト | `PascalCase`＋役割語（`View`・`Panel`・`Chip`・`Orb`など） | `CardView.tscn` |
| モーダル | `PascalCase`＋`Dialog` | `SaveDialog.tscn` |
| Theme・StyleBoxなどの`.tres` | `PascalCase`。Themeは`〜Theme`、StyleBoxは用途名 | `MainTheme.tres`、`PanelGold.tres` |
| Theme Type Variation | `PascalCase`。親の型名を含める。状態は接尾に | `PrimaryButton`、`SelectedCard` |
| ノード名 | `PascalCase`＋役割語。型ではなく役割を表す | `HandContainer`、`EndTurnButton`、`EnemyHpBar` |
| GDScriptから参照するノード | **シーン内一意名（`%`）**にし、`@onready var _end_turn_button: Button = %EndTurnButton`で取る | `%EndTurnButton` |
| シグナル | 「〜した（過去形）」か「〜を求める」。`snake_case` | `card_played`、`new_run_requested` |
| メンバー変数 | 非公開は先頭`_`の`snake_case` | `_resume_button` |

- 装飾だけのノード（背景の`ColorRect`など）はGDScriptから参照しないので一意名を付けない。
- ノード名は日本語にしない（識別子は英語。表示文言は`Text`プロパティやGameTextで）。

## 4. Theme・Resourceの規則

- 色・フォント・余白・ボタンやパネルの見た目は、`MainTheme.tres`と`Theme/Styles/`に集める。画面の`.tscn`ごとのTheme overrideは、その画面だけの例外に限る。
- 現行のコード側の定数（`Ui/palette.gd`など）は、画面の移行で使われなくなった時点で、Themeの値へ移して削除する（一括の先行移行はしない）。
- 共有Resourceを変更するとほかの画面に波及する。AIが既存の`.tres`を変更するときは、作業範囲を依頼に明示する（§5）。

## 5. 担当分離

- ユーザーは`.tscn`／`.tres`の見た目をGodotエディタで調整する。**AIは既存の見た目の値を変更しない**（構造・接続・スクリプトの付与が主）。
- AIが既存の`.tscn`／`.tres`を変更する場合、Issue／依頼に**対象ファイルと変更の種類**を明示する。無ければ停止して確認する。
- **同一シーンの同時編集をしない。** 着手前に対象シーンを宣言し、ユーザーが調整中でないか確認する。
- PRに、変更した`.tscn`／`.tres`の一覧（新規／構造のみ変更／値を変更）とユーザーが調整すべき点、目視未確認の点を書く。
- 詳細：[スキルのreferences/ownership.md](../.claude/skills/throne-godot-ui/references/ownership.md)

## 6. 画面移行の進め方

1. 1画面を選び、Issueで承認範囲（対象画面・触る`.tscn`／`.tres`）を決める。最初の試行はタイトル画面。
2. 移行前の画面を[UI_CURRENT_SCREENS](UI_CURRENT_SCREENS.md)の記録と比較できるようにする（操作の欠落が無いこと）。
3. 画面シーン・部品シーンを作り、Themeを適用する。`.gd`は反映・入力に縮める。コード生成UIとの混在は残さない。
4. GUT・`tools/verify_load.sh`・CIで確認し、見た目はユーザーがエディタ／実行で確認・調整する。
5. 移行後のスクリーンショットを記録に追加し、移行状況を更新する。
