# 設計・運用資料の入口

> **どの情報の正本がどこにあるかを示す索引。** このファイルに仕様数値・実装状況を再定義しない。移行の作業は[Issue #21](https://github.com/elizabeeeth555/throne-of-succession/issues/21)で管理。

| 正本 | 役割 | 更新時 |
|---|---|---|
| [PROJECT](PROJECT.md) | このrepoの目的、環境、操作権限、既存Vercel自動連携の例外 | 設定・承認境界が変わった時 |
| [WORKFLOW](WORKFLOW.md) | 人・相談AI・Codexの役割、Issue駆動の8工程、Git保護 | 開発工程の変更時 |
| [CODING_STANDARDS](CODING_STANDARDS.md) | コード品質・テスト・レビュー基準 | 品質規約変更時 |
| [SPEC](SPEC.md) | **現在合意されたゲーム仕様とM2の設計方針** | 重要仕様を採用・変更した時 |
| [プレイ計測仕様](features/play-telemetry.md) | 計測の機能別正本（第1段階と第2段階の合意範囲を区別） | 計測仕様を採用・変更した時 |
| [MEMO](MEMO.md) | **前の議論の続き：未決・次に判断すること** | 議論の重要な節目 |
| [ROADMAP](ROADMAP.md) | 長期目標、M0〜M6の順序と完了判断 | 開発方針・段階の変更時 |
| [GitHub Issues](https://github.com/elizabeeeth555/throne-of-succession/issues) | **実行タスク・Codexへの作業指示・受入条件** | タスクの着手・変更・完了時 |
| [GitHub PR](https://github.com/elizabeeeth555/throne-of-succession/pulls)・CI | 実装差分、検証、レビュー、マージの事実 | GitHubの操作で自動的に記録 |
| [AGENTS](../AGENTS.md) | AI向けの短い資料入口 | 参照順序変更時 |
| [Codex Skills](../.agents/skills) | Issue起案・実装・レビュー・資料整合の定型手順。実行環境での呼出しは別途検証 | 定型作業・Skill検証時 |

## 別チャットで作業を再開する

- **「前の話の続きは？」**：MEMO → 関連するSPEC／機能別正本 → 該当Issue。直前の採否・未決事項を復元。
- **「プロジェクト全体で次に何をする？」**：ROADMAP → open Issue → 関連PR・CI・最新main。現在のマイルストーンと依存関係から提案。
- **「今の仕様は？」**：mainのSPECと機能別正本。最新の合意が未マージなら作業ブランチの差分／Issueを確認し、main未反映と明記。
- **「Codexに実装してほしい」**：承認した変更がIssue化されていることを確認し、Issue番号を渡す。Codexは原文・参照仕様・規約を取得して作業。Issueにアクセスできない場合は停止する。

## 二重管理と採否の原則

- **正式仕様＝SPEC、未決の議論＝MEMO、具体作業＝Issue、長期計画＝ROADMAP、作業の結果＝PR・CI・Git**。
- SPECには現在有効な数値と条件だけ。歴史的な比較値・検証ログ・古い進捗は必要に応じてPR・Git履歴へ。
- 採否の異なる案を混ぜない。過去のconfirmedを後のtentativeで勝手に置換しない。仕様承認、ブランチ反映、実装完了、CI成功、mainマージ、公開、実機確認はそれぞれ別。
- 新しい機能のために文書を増やすのは単一SPECでは責務が分かりにくくなった時だけ。実装のレポートは原則Issue・PRに残す。
- 旧`docs/status.md`を作業状況の参照先から外し、進捗はIssue・PR・CIへ移した。固定Inbox Issue本文によるメモ索引も**廃止する**。移行確認後に旧Issueの扱いを決める。旧メモ全体は[保存済みの旧MEMO](https://github.com/elizabeeeth555/throne-of-succession/blob/chore/decision-memo/docs/MEMO.md)を参照し、移行が終わるまで旧ブランチとIssue #2の履歴を保護する。
- 旧版`roguelike-card-game`のルールやコードは無条件に移植しない。新しいPoCの仮バランスを恒久仕様とは扱わない。
