# GDSCRIPT_CONVENTIONS — GDScript移行の置き場所・命名・テスト

> **アプリ固有**。GDScript全面移行の決定（2026-12-12、[Issue #68](https://github.com/elizabeeeth555/throne-of-succession-game/issues/68)）の基盤規約。仕様はSPEC、権限はWORKFLOW、コード品質はCODING_STANDARDS、UI方式は[UI_CONVENTIONS](UI_CONVENTIONS.md)が正本。層の責務と依存方向は[PROJECT](PROJECT.md#godotc版の実装方針2026-11-18confirmed2026-12-01godot版向けに改訂)のまま変えない。

## 1. 移行の進め方

- C#（`core/`・`content/`・`core.Tests/`・`game/`のC#）を**残したまま**、GDScript版を併置してから切り替える。mainは常に動く状態を保つ。C#とその設定（.NET）の削除は最終段階の別Issue。
- 移植は後続Issueで層・機能ごとに行う。**本基盤の段階ではゲームコードは移植しない**（サンプルテストのみ）。
- 移行完了までCIはdotnet検査（`check.yml`）とGUT（`godot.yml`の`gut`ジョブ）の両方を回す。

## 2. 置き場所

GDScriptは`game/`（Godotプロジェクトの`res://`）の中に置く。リポジトリ直下の`core/`・`content/`（C#）とは別物。

```
game/
  core/            ルール・状態遷移・カード効果・マナ・ボスの判断（旧 core/ 相当）
  content/         コアの型で定義するゲームの中身（旧 content/ 相当）
  Screens/ Parts/ Dialogs/ …   画面・部品・モーダル（表示と入力。[UI_CONVENTIONS] §2）。.gdは同名の.tscnと同じフォルダ
  test/
    unit/          GUTのテスト（test_*.gd）。core／contentのテストはここ
  addons/gut/      GUT（外部コード。編集しない）
  .gutconfig.json  GUTの設定
```

- **`game/core/`・`game/content/`は`Node`・シーン・`Input`・`get_tree()`などシーンツリーへの依存を持たない。** `RefCounted`か`Resource`派生で書き、乱数・時刻は外から渡す。ルール判断はここ、画面は表示と入力だけ（依存方向は`Screens`等 → `content` → `core`）。
- テストは`game/test/unit/`の下に、対象の置き場所と同じ階層で並べる（例：`game/core/mana/pool.gd` → `game/test/unit/core/mana/test_pool.gd`）。
- 新しいフォルダが必要になったら、この表を更新する。

## 3. 命名

| 対象 | 規則 | 例 |
|---|---|---|
| ファイル | `snake_case.gd` | `card_instance.gd` |
| `class_name` | `PascalCase`。**ファイル名のsnake_caseをPascalCaseにしたもの**に一致させる | `card_instance.gd` → `CardInstance` |
| 画面・部品・モーダルのスクリプト | 対応する`.tscn`と同じ階層で同名。`class_name`はUI_CONVENTIONS §3の語（`〜Screen`・`〜View`・`〜Dialog`） | `title_screen.gd` ＝ `TitleScreen`（`.tscn`は従来どおりPascalCase名） |
| テスト | ファイル`test_<対象>.gd`、`extends GutTest`。`class_name`は付けない。関数は`test_<振る舞い>` | `test_pool.gd`・`func test_spend_reduces_total()` |
| 関数・変数・シグナル | `snake_case`。シグナルは過去形（`card_played`）か要求（`new_run_requested`） | |
| 定数・enum値 | `CONSTANT_CASE`。enum名は`PascalCase` | `MAX_HAND_SIZE` |
| 非公開メンバー | 先頭`_` | `_resume_button` |

- `class_name`はプロジェクト全体で一意。**Godot組み込みのクラス名（`Node`・`Timer`・`Resource`など）と同名にしない。**
- 識別子は英語、コメントは日本語で「なぜ」を書く。マイルストーン名・PoCなど開発段階の語を書かない（CODING_STANDARDSと同じ）。
- 型注釈を付ける（引数・戻り値・変数）。`.gd`はタブでインデントする（`.editorconfig`）。

## 4. テスト（GUT）

- フレームワークは**GUT 9.7.1**。`game/addons/gut/`に取り込み済み（版・取得元・tarballのsha256は`tools/gut-version`）。プラグインは`project.godot`で有効化済み。更新は`tools/gut-version`の更新と`addons/gut/`の丸ごと置換を1PRで行う。
- 実行：`GODOT=<godot実行ファイル> tools/test_gut.sh`（headless。`tools/godot-version`の版を`tools/install_godot.sh`で取得できる）。GUTの失敗、テスト0件、`SCRIPT ERROR`のいずれかで非ゼロ終了する。CIは`godot.yml`の`gut`ジョブ。
- GUT自体のサンプルは`game/test/unit/test_sample.gd`。最初の実テストを置いたら削除する。
- ルール変更は`game/core/`・`game/content/`のGUTテストで検証する（Godotのシーンを開かない）。
