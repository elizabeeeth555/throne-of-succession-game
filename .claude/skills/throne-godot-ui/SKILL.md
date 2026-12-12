---
name: throne-godot-ui
description: 継戦の王座（Godot 4 C#）でUI・画面シーン（.tscn/.tres）・game/配下のC#を実装・レビューするときに使う。全画面シーン方式の作法、Godot 3系APIの禁止、core/content/gameの層、ユーザーが視覚調整するファイルの扱いを定める。
---

# 継戦の王座：Godot UI・実装スキル

実装セッションとレビューセッションの**両方**が読む。正本は[docs/UI_CONVENTIONS.md](../../../docs/UI_CONVENTIONS.md)（命名・置き場所の決定）。本スキルは作法の要点と判定チェックリスト。仕様は[SPEC](../../../docs/SPEC.md)、権限・承認は[WORKFLOW](../../../docs/WORKFLOW.md)、コード品質は[CODING_STANDARDS](../../../docs/CODING_STANDARDS.md)が正本で、ここでは再定義しない。

## 前提（2026-12-11決定）

- UI方式は**全画面シーン方式**に統一。見た目は`.tscn`／`.tres`、C#は状態反映・入力・動的生成。
- 画面単位で完全移行する。**1画面の中でコード生成UIとシーンUIを混在させるツギハギはしない。**
- 配置・サイズなどの微調整は、ユーザーが画面を見ながらGodotエディタで行う。数値をAIに指示して直させる往復を前提にしない。
- Godot 4.7.2 (.NET)・.NET 10。実行環境にGodotが無いことがある。その場合、見た目は確認できない。**確認していない見た目を「確認済み」と報告しない。**

## 必ず守る（要約）

1. 見た目（配置・サイズ・色・フォント・StyleBox）は`.tscn`／`.tres`（Theme・共有Resource）に置く。
2. C#でやるのは、状態の反映（表示更新）、入力の受付、動的な個数のノードの生成だけ。
3. コードでControlを大量生成しない。繰り返し要素は部品シーンを`Instantiate()`する。
4. 配置値（`Position`・`Size`・`Offset*`・`AddTheme*Override`）をコードで上書きしない。
5. 画面全体を全消去して再構築しない。変わった部分だけ更新する（差分更新）。
6. coreにGodot依存を持ち込まない。ルールの判断はcore、gameは表示と入力。
7. Godot 3系のAPIを使わない（[references/godot-csharp.md](references/godot-csharp.md)）。
8. ユーザーが調整する`.tscn`／`.tres`をAIが変更するときは、作業範囲をIssue／PRに明示し、同一シーンを同時に編集しない（[references/ownership.md](references/ownership.md)）。

## 詳細（必要なときだけ読む）

| 場面 | 読むもの |
|---|---|
| C#を書く（シグナル・`[Export]`・ノード参照・禁止API・アンカー／コンテナ） | [references/godot-csharp.md](references/godot-csharp.md) |
| 画面・部品を作る／直す（シーンとC#の分担、動的生成、差分更新） | [references/ui-construction.md](references/ui-construction.md) |
| 手札・カード部品・モーダル・Tween | [references/card-game-ui.md](references/card-game-ui.md) |
| 層構成・依存方向・テスト・保存形式の版上げ | [references/project-layers.md](references/project-layers.md) |
| `.tscn`／`.tres`の担当分離・同時編集禁止・報告 | [references/ownership.md](references/ownership.md) |

## 実装セッションの手順

1. Issueの承認範囲に、触る`.tscn`／`.tres`が明記されているか確認する。無ければ停止して確認（新規ファイルの作成は範囲内でよい）。
2. 既存の画面・部品を探し、あれば再利用する。新規の部品は[UI_CONVENTIONS](../../../docs/UI_CONVENTIONS.md)の命名・置き場所に従う。
3. シーンを先に作り（ノード構成・Theme適用）、C#を後から付ける。
4. `dotnet build game/ThroneOfSuccession.sln`（PATHに`~/.dotnet`）の後、`tools/verify_load.sh`でロード検証（[process](../../../docs/workflow/process.md)「Godot検証層」）。画面に影響するなら`tools/capture.sh`のスクショをPR本文に添付。`dotnet test`が環境で動かないときは、その旨を報告し、CIの結果で補う。
5. PRに、変更した`.tscn`／`.tres`の一覧と、ユーザーが調整すべき点・目視未確認の点を書く。

## レビューセッションのチェックリスト

- [ ] 見た目の値（座標・サイズ・色）がC#にハードコードされていない（`Place(...)`・`new Color(...)`・`Position =`・`AddTheme*Override`）
- [ ] コードで`new Button()`等を画面の固定部分に使っていない（動的個数は部品シーンの`Instantiate()`）
- [ ] 画面全体のクリア・再構築（`QueueFree`の全子ノードループ）をしていない
- [ ] 1画面にコード生成UIとシーンUIが混在していない
- [ ] Godot 3系APIや文字列接続の`Connect`を使っていない
- [ ] `core`／`content`が`Godot`を参照していない（名前空間・csproj）
- [ ] `.tscn`／`.tres`の変更がIssueの承認範囲内で、PRに範囲と未確認点が書かれている
- [ ] 保存形式を変えたなら`RunSave.Version`を上げ、旧版のテストがある
- [ ] 目視未確認の見た目を確認済みと書いていない
