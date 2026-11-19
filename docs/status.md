# 現在の開発状態

> 現在地のスナップショット。仕様は [SPEC](SPEC.md) と機能別正本、固有設定と権限は [PROJECT](PROJECT.md)、運用は [WORKFLOW](WORKFLOW.md)。将来計画は [ROADMAP](ROADMAP.md)。

## 目的

- マナ抽選・公開マナ袋・プール持ち越しが戦略判断を生むか、戦闘PoCで検証する。
- 戦闘計測によりカード使用・マナ保存・勝敗・戦闘テンポを比較し、その後に構築と世代継承の検証へ進む。

## 確認できた状態（2026-11-19）

- **開発フロー**：active。共通ワークフローとコーディング規約はmainへ導入済み（PR #1／#3／#4／#7）。
- **戦闘PoC**：React／Vite／TypeScript。初期PoCは [PR #6](https://github.com/elizabeeeth555/throne-of-succession/pull/6) でmain反映済み。HP・各カード数値・マナ変換OFF等はPoCの試遊条件であり恒久仕様とは限らない。
- **リファクタリング**：[PR #11](https://github.com/elizabeeeth555/throne-of-succession/pull/11) は **mainマージ済み**（`a3edc4f`）。戦闘ロジックとUIの責務分離、回帰テスト、GitHub Actionsを導入。旧「main未反映」の記録は既に失効。
- **戦闘仕様**：確定ルール・試遊値・保留案は [SPEC](SPEC.md) で区別して管理。[PR #13](https://github.com/elizabeeeth555/throne-of-succession/pull/13) で STEP 1 の斬撃6ダメージを **main反映済み**（`fd613a9`）。増幅・破陣など次段階の改善案はmainへの実装完了を意味しない。
- **プレイ計測の仕様**：[PR #12](https://github.com/elizabeeeth555/throne-of-succession/pull/12) で [機能別正式仕様](features/play-telemetry.md) をmainに反映済み。戦闘イベント5種、分析5指標、ローカル保存・JSON出力・受入条件が対象。
- **計測の実装**：`feat/play-telemetry-local` に第1段階をcommit・push済み（初回HEAD `cadae9e`）。戦闘イベント、戦闘別localStorage保存、複数戦JSON出力、確認付き削除、検証、5指標集計を実装。**レビュー中・PR未作成・main未反映**。計測コードは戦闘コア・AI・`applyBattleAction.ts` に変更を加えていない。
- **CI**：計測実装の [GitHub Actions run 44447995898](https://github.com/elizabeeeth555/throne-of-succession/actions/runs/44447995898) で初回HEADのlint・typecheck・52テスト・build成功。後続修正コミットのCIは別途確認する。CI成功とブラウザ実機確認は別。
- **手動検証**：Chromiumの再戦／再読込／複数タブ／StrictMode／JSON出力・削除／障害通知、スマホ相当3幅・PC幅は実装担当の報告。相談AIによる同環境での独立再実行は未実施。**iPhone実機Safari未確認**。
- **公開・連携**：GitHubリポジトリはPrivate。既存Vercel連携の自動デプロイは [PROJECT](PROJECT.md) の承認範囲内。GitHub Pages一般公開・新規公開設定・手動デプロイは未承認。友人向け自動収集、同意取得、Supabase等の外部送信は第2段階であり未実装。
- **記録**：短期決定メモは `chore/decision-memo/docs/MEMO.md`、索引は [Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2)。mainの古いMEMOを最新版と取り違えない。
- **並行成果・保護**：関連ブランチを勝手に上書き・削除しない。GitHub上の未マージPRは今回の確認時点で0件。ローカルの未コミット・未追跡成果はGitHub接続から未確認であり操作対象外。

## 汎用ボスAI探索（M-017、2026-11-19）

- `refactor/boss-ai-legal-action-search` に合法な支払い集合の列挙、カード＋消費IDを保持した探索・実行、共通エンジンでの支払い検証を実装。レビュー前・main未反映。戦闘の基本値・UI・計測形式は変更しない。
- 勝利／通常探索を共通化し、同等状態の統合と仕事量上限を導入。上限・性能計測・評価の最小補正は [README](../README.md#ボスaiの合法行動探索m-017) に記録。M-017の決定メモとIssueは変更していない。

## 次の一手

- [x] 独立レビュー指摘 **R-008**（statusの古い記載）と **R-010**（当該戦闘の開始時マナプール上限で検証＋回帰テスト）を同一 `feat/play-telemetry-local` ブランチで修正・Pushした。実ファイルの再取得で内容確認済み。
- [ ] 追加修正後の最新HEADについて、GitHub Actionsのlint・typecheck・テスト・buildを再確認する（初回HEADの52テスト成功だけで今回の修正を合格扱いしない）。
- [ ] R-009：ブラウザの**タブ複製／openerからの複製**で `session_id` が重複しないか実ブラウザで確認する。未確認ならそのまま報告し、安易に「対応済み」としない。
- [ ] 計測のPR作成・mainマージは各操作の別途明示承認後。iPhone実機Safariは可能ならPR前後に確認する。
- [ ] カード改善STEP 2以降は計測実装とは独立した仕様確認・ブランチ・レビューで進める。
- [ ] 友人向け自動収集・同意・保存先・保持期間・再送方針を第2段階で設計する。

次の開発の重点はM1の戦闘PoC検証。未承認の調整案を計測機能へ混ぜない。
