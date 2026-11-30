# 設計・運用資料の入口

> **どの情報の正本がどこにあるかを示す索引。** このファイルに仕様数値・実装状況を再定義しない。進行状況は関連Issue・PR・CIから確認する。

| 正本 | 役割 | 更新時 |
|---|---|---|
| [PROJECT](PROJECT.md) | このrepoの目的、環境、操作権限、既存Vercel自動連携の例外 | 設定・承認境界が変わった時 |
| [WORKFLOW](WORKFLOW.md) | 人・相談AI・Codexの役割、Issue駆動の8工程、Git保護 | 開発工程の変更時 |
| [CODING_STANDARDS](CODING_STANDARDS.md) | コード品質・テスト・レビュー基準 | 品質規約変更時 |
| [SPEC](SPEC.md) | **確定したゲーム仕様・対象スコープ・実装状態**。機能別正本と数値を重複しない | 仕様の採用・変更時、実装完了時 |
| [承認済みM4 PCモック](mockups/m4/README.md) | 画面配置・状態例。数値・動作の正本はSPEC | 画面案の承認・変更時 |
| [プレイ計測仕様](features/play-telemetry.md) | **計測イベント・保存・同意の唯一の正本**（TEL-001／002） | 計測仕様の採用・変更、実装完了時 |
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
- **「Codexに実装してほしい」**：Issueの固定SHAのSPEC・対象スコープ・作業ブランチ・操作許可を確認し、Issue番号を渡す。Codexは原文・参照仕様・規約を実取得して作業。取得できなければ停止する。

## 二重管理と採否の原則

- **正式仕様＝SPEC、未決の議論＝MEMO、具体作業＝Issue、長期計画＝ROADMAP、作業の結果＝PR・CI・Git**。
- SPECには**その対象スコープで採用済みの仕様と、実装済み／未実装の2状態**を置く。M1試遊値はM2へ自動適用しない。設計方針は実装できたかの判定対象にしない。過去数値はGit履歴へ。
- 採否の異なる案を混ぜない。過去のconfirmedを後のtentativeで勝手に置換しない。仕様承認、ブランチ反映、実装完了、CI成功、mainマージ、公開、実機確認はそれぞれ別。
- 新しい機能のために文書を増やすのは単一SPECでは責務が分かりにくくなった時だけ。実装のレポートは原則Issue・PRに残す。
- 新フローでは`docs/status.md`と固定Inbox索引を使用しない。旧status・固定Inbox [Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2)・[旧MEMOブランチ](https://github.com/elizabeeeth555/throne-of-succession/blob/21f4eb88090e7a91be7dee011079f2420235f572/docs/MEMO.md)は過去の履歴として保護し、運用正本と混同しない。
- 旧版`roguelike-card-game`のルールやコードは無条件に移植しない。新しいPoCの仮バランスを恒久仕様とは扱わない。
