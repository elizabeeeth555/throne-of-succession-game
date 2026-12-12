# プロジェクト規約：層・依存・テスト・保存形式

正本は[PROJECT「Godot＋C#版の実装方針」](../../../../docs/PROJECT.md)と[CODING_STANDARDS](../../../../docs/CODING_STANDARDS.md)。ここは実装時に見落としやすい点の再掲ではなく、UI作業での判定基準。

## 層と依存方向

```
game  →  content  →  core
game  →  core
core.Tests → core, content
```

- `core/`：ルール・状態遷移・カード効果・マナ・ボスの判断。**純C#。`Godot`名前空間・`Godot.*`のNuGet参照を持ち込まない。** 乱数・時刻は外から渡す。
- `content/`：`core`の型で定義するゲームの中身（カード・敵・英雄・ランの構成）。Godot非依存。参照は`content`→`core`の一方向だけ。
- `game/`：Godotプロジェクト。表示と入力だけ。coreの公開操作を呼ぶ側。ルール判断（使えるか・合法な対象・勝敗）をここで再実装しない。
- 逆向き（`core`→`game`）の参照や、`game`側のenum・型をcoreが知る形にしない。表示用の文言・色・画像の対応は`game`側で持つ。

## テスト

- ルール変更はcoreのxUnit（`core.Tests/`）で自動テストする。Godotを起動しない。
- UI（`game/`）のロジックは薄く保つ。UIから切り出せる判断（選択の状態、可否）はcoreのテストできる型へ置く。
- 環境によって`dotnet test`が動かない場合がある。その場合は`dotnet build game/ThroneOfSuccession.sln`（PATHに`~/.dotnet`）までを実施し、CIの結果で補い、未実施をPRに書く。コード変更が無い（文書・シーンのみ）ならその旨も書く。
- CIの検査：空白・インデント（`dotnet format whitespace`）、coreテスト、gameビルド。`.cs`はタブを入れない（`.editorconfig`に従う）。

## 保存形式の版上げ

- ラン保存は`core/Run/RunSave.cs`の`RunSave.Version`で版管理される。版が違うデータは`VersionMismatch`として返し、続きからは再開させない。
- **保存されるデータの形（項目の追加・削除・意味の変更）を変えたら、`Version`を上げる。** 上げる／上げないの判断と旧版の扱いはPRに書く。互換性を破る変更はCODING_STANDARDS 10.2の事前確認が必要。
- 画面の移行（見た目だけの変更）は保存形式を変えない。変えるなら別のIssueで承認を取る。

## ファイルの置き場所とC#規約

- 識別子は英語、コメントは日本語。コメントには「なぜ」を書く。マイルストーン名・PoCなど開発段階の語を名前・コメントに書かない（SPECの項目IDの参照はよい）。
- 未使用の抽象・汎用基盤を先行して作らない。
- 置き場所・命名は[UI_CONVENTIONS](../../../../docs/UI_CONVENTIONS.md)。
