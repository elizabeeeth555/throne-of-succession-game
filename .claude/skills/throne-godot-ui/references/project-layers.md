# プロジェクト規約：層・依存・テスト・保存形式

正本は[PROJECT「Godot＋C#版の実装方針」](../../../../docs/PROJECT.md)・[GDSCRIPT_CONVENTIONS](../../../../docs/GDSCRIPT_CONVENTIONS.md)・[CODING_STANDARDS](../../../../docs/CODING_STANDARDS.md)。ここはUI作業での判定基準。

## 層と依存方向

層の責務と依存方向はGDScript移行後も変えない。

```
Screens / Parts / Dialogs（表示と入力） →  content  →  core
Screens / Parts / Dialogs               →  core
```

- `core`：ルール・状態遷移・カード効果・マナ・ボスの判断。**シーンツリーへの依存（`Node`・シーン・`Input`・`get_tree()`）を持ち込まない。** `RefCounted`か`Resource`派生で書き、乱数・時刻は外から渡す。
- `content`：`core`の型で定義するゲームの中身（カード・敵・英雄・ランの構成）。シーンツリー非依存。参照は`content`→`core`の一方向だけ。
- 画面層（`Screens/`・`Parts/`・`Dialogs/`）：表示と入力だけ。coreの公開操作を呼ぶ側。ルール判断（使えるか・合法な対象・勝敗）をここで再実装しない。
- 逆向き（`core`→画面）の参照や、画面側のenum・型をcoreが知る形にしない。表示用の文言・色・画像の対応は画面側で持つ。

### 移行期間中（C#とGDScriptの併存）

- C#の層（リポジトリ直下の`core/`・`content/`・`core.Tests/`・`game/`のC#）と、GDScriptの層（`game/core/`・`game/content/`・`game/test/`）は**別物**。移植は後続Issueで層・機能ごとに行い、C#の削除は最終段階の別Issue。
- GDScript側からC#のcoreを呼ぶ（またはその逆）橋渡しを、依頼の範囲外で作らない。
- 同じルールをC#とGDScriptの両方に実装している期間は、挙動の同一性をテストで確認する（移植Issueの承認範囲に従う）。

## テスト

- ルール変更は`game/core/`・`game/content/`のGUTテスト（`game/test/unit/`）で自動テストする。テストは対象と同じ階層に置く（`game/core/mana/pool.gd` → `game/test/unit/core/mana/test_pool.gd`）。Godotのシーンを開かない。
- 実行：`GODOT=<godot実行ファイル> tools/test_gut.sh`。GUTの失敗・テスト0件・`SCRIPT ERROR`のいずれかで非ゼロ終了する。GUTは`game/addons/gut/`（外部コード。編集しない。更新は`tools/gut-version`と併せて1PR）。
- 画面のロジックは薄く保つ。画面から切り出せる判断（選択の状態、可否）はcoreのテストできる型へ置く。
- Godotが無い環境ではGUTが動かない。その場合は未実施をPRに書き、CIの`gut`ジョブの結果で補う。コード変更が無い（文書・シーンのみ）ならその旨も書く。
- 移行期間中は、C#側の検査（`dotnet format whitespace`・coreテスト・gameビルド。`.cs`はタブを入れない）もCIで回る。C#に触れた場合のみ手元で`dotnet build game/ThroneOfSuccession.sln`（PATHに`~/.dotnet`）。
- ロード検証・スクショ：`tools/verify_load.sh`・`tools/capture.sh`（[process](../../../../docs/workflow/process.md)「Godot検証層」）。

## 保存形式の版上げ

- ラン保存は`RunSave.Version`（C#は`core/Run/RunSave.cs`。GDScriptへ移植後は対応する版定数）で版管理される。版が違うデータは`VersionMismatch`として返し、続きからは再開させない。
- **保存されるデータの形（項目の追加・削除・意味の変更）を変えたら、`Version`を上げる。** 上げる／上げないの判断と旧版の扱いはPRに書く。互換性を破る変更はCODING_STANDARDS 10.2の事前確認が必要。
- 画面の移行（見た目だけの変更）は保存形式を変えない。変えるなら別のIssueで承認を取る。
- C#→GDScriptの移植で保存形式（シリアライズ形）を変える場合は、互換性を破る変更として扱い、別Issueで承認を取る。

## ファイルの置き場所とGDScript規約

- 識別子は英語、コメントは日本語。コメントには「なぜ」を書く。マイルストーン名・PoCなど開発段階の語を名前・コメントに書かない（SPECの項目IDの参照はよい）。
- 型注釈を付ける。`.gd`はタブでインデントする（`.editorconfig`）。
- 未使用の抽象・汎用基盤を先行して作らない。
- 置き場所・命名は[UI_CONVENTIONS](../../../../docs/UI_CONVENTIONS.md)と[GDSCRIPT_CONVENTIONS](../../../../docs/GDSCRIPT_CONVENTIONS.md)。
