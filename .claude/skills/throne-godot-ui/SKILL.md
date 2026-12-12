---
name: throne-godot-ui
description: 継戦の王座（Godot 4 GDScript）でUI・画面シーン（.tscn/.tres）・game/配下のGDScriptを実装・レビューするときに使う。全画面シーン方式の作法、Godot 3系APIの禁止、core/content/gameの層、ユーザーが視覚調整するファイルの扱いを定める。移行期間中はC#（旧）との併存にも対応する。
---

# 継戦の王座：Godot UI・実装スキル

実装セッションとレビューセッションの**両方**が読む。正本は[docs/UI_CONVENTIONS.md](../../../docs/UI_CONVENTIONS.md)（UI方式・命名・置き場所）と[docs/GDSCRIPT_CONVENTIONS.md](../../../docs/GDSCRIPT_CONVENTIONS.md)（GDScriptの置き場所・命名・テスト）。本スキルは作法の要点と判定チェックリスト。仕様は[SPEC](../../../docs/SPEC.md)、権限・承認は[WORKFLOW](../../../docs/WORKFLOW.md)、コード品質は[CODING_STANDARDS](../../../docs/CODING_STANDARDS.md)が正本で、ここでは再定義しない。

## 前提（2026-12-11・12-12決定）

- UI方式は**全画面シーン方式**に統一。見た目は`.tscn`／`.tres`、GDScriptは状態反映・入力・動的生成。
- 言語は**GDScript全面移行**（2026-12-12、Issue #68）。C#（`core/`・`content/`・`core.Tests/`・`game/`のC#）は**移行完了まで残す**。移行は後続Issueで層・機能ごとに行い、C#の削除は最終段階の別Issue。
- 画面単位で完全移行する。**1画面の中でコード生成UIとシーンUIを混在させるツギハギはしない。**
- 配置・サイズなどの微調整は、ユーザーが画面を見ながらGodotエディタで行う。数値をAIに指示して直させる往復を前提にしない。
- 実行環境にGodotが無いことがある。その場合、見た目は確認できない。**確認していない見た目を「確認済み」と報告しない。**

## 移行期間中の注意（C#とGDScriptの併存）

- 新規・移植するスクリプトはGDScript（`.gd`）で書く。既存のC#を、依頼の範囲外で書き換えない。
- 1画面のスクリプトはC#かGDScriptのどちらかに決める。**1画面にC#とGDScriptを混在させない**（画面単位で完全移行）。
- 移植元のC#が`game/`にある間は、その`.cs`と`.gd`が同名で並ばないよう、画面の切り替えと同じ単位で旧`.cs`を削除する（`.tscn`の`script`も付け替える）。
- C#側のコードを触る場合に限り、旧作法（`GetNode<T>`・`[Export]`・`partial class`・`dotnet build`）を使う。判断に迷えば、依頼のIssueの範囲を確認する。
- 移行完了までCIはdotnet検査（`check.yml`）とGUT（`godot.yml`の`gut`ジョブ）の両方が走る。
- GDScriptの層（`game/core/`・`game/content/`）は、リポジトリ直下のC#の`core/`・`content/`とは別物。混同しない。

## 必ず守る（要約）

1. 見た目（配置・サイズ・色・フォント・StyleBox）は`.tscn`／`.tres`（Theme・共有Resource）に置く。
2. GDScriptでやるのは、状態の反映（表示更新）、入力の受付、動的な個数のノードの生成だけ。
3. コードでControlを大量生成しない。繰り返し要素は部品シーンを`instantiate()`する。
4. 配置値（`position`・`size`・`offset_*`・`add_theme_*_override`）をコードで上書きしない。
5. 画面全体を全消去して再構築しない。変わった部分だけ更新する（差分更新）。
6. `game/core/`・`game/content/`にシーンツリー依存（`Node`・`Input`・`get_tree()`）を持ち込まない。ルールの判断はcore、画面は表示と入力。
7. Godot 3系のAPIを使わない（[references/godot-gdscript.md](references/godot-gdscript.md)）。
8. ユーザーが調整する`.tscn`／`.tres`をAIが変更するときは、作業範囲をIssue／PRに明示し、同一シーンを同時に編集しない（[references/ownership.md](references/ownership.md)）。

## 詳細（必要なときだけ読む）

| 場面 | 読むもの |
|---|---|
| GDScriptを書く（シグナル・`@export`・ノード参照・型注釈・禁止API・アンカー／コンテナ） | [references/godot-gdscript.md](references/godot-gdscript.md) |
| 画面・部品を作る／直す（シーンとGDScriptの分担、動的生成、差分更新） | [references/ui-construction.md](references/ui-construction.md) |
| 手札・カード部品・モーダル・Tween | [references/card-game-ui.md](references/card-game-ui.md) |
| 層構成・依存方向・テスト（GUT）・保存形式の版上げ | [references/project-layers.md](references/project-layers.md) |
| `.tscn`／`.tres`の担当分離・同時編集禁止・報告 | [references/ownership.md](references/ownership.md) |

## 実装セッションの手順

1. Issueの承認範囲に、触る`.tscn`／`.tres`が明記されているか確認する。無ければ停止して確認（新規ファイルの作成は範囲内でよい）。
2. 既存の画面・部品を探し、あれば再利用する。新規の部品は[UI_CONVENTIONS](../../../docs/UI_CONVENTIONS.md)・[GDSCRIPT_CONVENTIONS](../../../docs/GDSCRIPT_CONVENTIONS.md)の命名・置き場所に従う。
3. シーンを先に作り（ノード構成・Theme適用）、GDScriptを後から付ける。
4. 検証：`GODOT=<godot実行ファイル> tools/test_gut.sh`（GUT）、`tools/verify_load.sh`（ロード検証。[process](../../../docs/workflow/process.md)「Godot検証層」）。画面に影響するなら`tools/capture.sh`のスクショをPR本文に添付。C#に触れた場合のみ追加で`dotnet build game/ThroneOfSuccession.sln`（PATHに`~/.dotnet`）。環境でテストが動かないときは、その旨を報告し、CIの結果で補う。
5. PRに、変更した`.tscn`／`.tres`の一覧と、ユーザーが調整すべき点・目視未確認の点を書く。

## レビューセッションのチェックリスト

- [ ] 見た目の値（座標・サイズ・色）がGDScriptにハードコードされていない（`position =`・`Color(...)`・`add_theme_*_override`）
- [ ] コードで`Button.new()`等を画面の固定部分に使っていない（動的個数は部品シーンの`instantiate()`）
- [ ] 画面全体のクリア・再構築（`queue_free`の全子ノードループ）をしていない
- [ ] 1画面にコード生成UIとシーンUIが混在していない／C#とGDScriptが混在していない
- [ ] Godot 3系API（`yield`・`instance()`・`onready var`・文字列接続の`connect`）を使っていない
- [ ] `game/core/`・`game/content/`がシーンツリー（`Node`・`Input`・`get_tree()`）に依存していない
- [ ] 型注釈があり、`class_name`が命名規則（ファイル名のPascalCase、組み込みクラスと非衝突）に従っている
- [ ] テスト（`game/test/unit/`）が対象と同じ階層に置かれ、`test_*.gd`・`extends GutTest`の形である
- [ ] `.tscn`／`.tres`の変更がIssueの承認範囲内で、PRに範囲と未確認点が書かれている
- [ ] 保存形式を変えたなら`RunSave.Version`（移植後は対応する版定数）を上げ、旧版のテストがある
- [ ] 目視未確認の見た目を確認済みと書いていない
