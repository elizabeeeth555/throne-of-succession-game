# 継戦の王座（Throne of Succession）— Godot開発版

> 王を討て。そして、王となれ。

**ジャンル：** ソロプレイ向け世代継承型ローグライクカードゲーム。  
**このrepoの位置づけ：** ゲームエンジン版（Godot＋C#を暫定候補として適性検証中、正式採用は未決）の開発用repo。

「前回の自分が、次回の敵になる」を核に、公開マナ袋・色付きマナの抽選・温存と、道中のデッキ構築による選択の面白さを作る。

## 旧Web版との関係

React／Vite／TypeScriptで作ったWeb版の戦闘PoC・M2試遊・プレイ計測は、旧Web版repo [elizabeeeth555/throne-of-succession](https://github.com/elizabeeeth555/throne-of-succession) にある。このrepoはそこから資料を引き継いで分離したもので、Web版のコード・ビルド設定・外部サービス設定は持たない。旧Web版のコードをそのまま移植することは前提にしない。

## 現在の状態

- ゲーム本体のコードはまだない。エンジン・.NETの導入やビルド・テストは、適性検証PoCのIssueで追加する。
- 現在のCIはClaude Code用ガード（`.claude/hooks/`）のテストだけを実行する。一括検証コマンドは[PROJECT](docs/PROJECT.md)に置く。
- 仕様の数値・例外・未採用の将来案はREADMEに再定義しない。[SPEC](docs/SPEC.md)の実装状態は旧Web版に対するもの。

## 開発資料

- [AGENTS — AI向け入口](AGENTS.md) ／ [資料索引](docs/README.md)
- [SPEC — 適用スコープ・実装状態付きの確定仕様](docs/SPEC.md)
- [MEMO — 検討中の案と次に決めること](docs/MEMO.md)
- [ROADMAP — プロジェクト全体のM0〜M6](docs/ROADMAP.md)
- [PROJECT — 技術構成・権限・検証コマンド](docs/PROJECT.md)
- [WORKFLOW — 共通のIssue駆動開発工程](docs/WORKFLOW.md) ／ [CODING_STANDARDS](docs/CODING_STANDARDS.md)
- [承認済みM4 PCモック](docs/mockups/m4/README.md)
- [GitHub Issues — 実行タスク](https://github.com/elizabeeeth555/throne-of-succession-game/issues) ／ [Pull Requests — 差分・検証・マージ](https://github.com/elizabeeeth555/throne-of-succession-game/pulls)

現在の次の作業はROADMAPとopen Issue／PRを取得して判断する。
