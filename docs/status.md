# 現在の開発状態

> 現在地のスナップショット。仕様は [SPEC](SPEC.md)、固有設定と権限は [PROJECT](PROJECT.md)、運用は [WORKFLOW](WORKFLOW.md)。計画の草案は [ROADMAP](ROADMAP.md)。

## 目的

- 戦闘PoCで、色付きマナ抽選・公開マナ袋・プール持ち越しが意味のある戦略判断を生むか検証する。
- 検証後、デッキ×マナ袋の構築と世代継承のPoCへ進む（段階計画は草案）。

## 確認できた状態（2026-11-18）

- **開発フロー**：active。初期設定・共通規約のmain導入済み（PR #1／#3／#4／#7）。
- **戦闘PoC**：React／Vite／TypeScriptの実装が [PR #6](https://github.com/elizabeeeth555/throne-of-succession/pull/6) でmainへ反映済み。現在は試遊・バランス検証段階で、HP40・5枚のカード数値・マナ変換OFFなどは試遊用の暫定条件。
- **世界観**：旧版の世界観のみ [PR #5](https://github.com/elizabeeeth555/throne-of-succession/pull/5) でmainへtentativeとして反映。物語・世代継承は未実装。
- **ロードマップと設計方針**：[PR #8](https://github.com/elizabeeeth555/throne-of-succession/pull/8) でmainに反映済み。ロードマップはtentative、Unity移行を意識した責務分離はconfirmed。
- **初期PoC文書**：[戦闘仕様草案](poc-01-battle-spec.md)・[UI草案](poc-01-ui.md)・[実装用暫定案](poc-01-implementation-draft.md) はmainに収載済み。旧資料ブランチ固有の未統合コミットはなし。資料のmain収載と正式仕様化は区別する。
- **記録**：固定Inboxは [Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2)。短期メモ本体は `chore/decision-memo` の `docs/MEMO.md`（mainの同名ファイルは最新版ではない）。
- **検証**：実装側からlint／typecheck／19件のテスト／buildとブラウザ試験の成功報告あり。こちらで独立再実行は未実施。iPhoneからの画面閲覧とVercelプレビュー利用はユーザー報告。GitHub Actionsワークフローは未設置。
- **公開**：GitHubリポジトリはPrivate。Public化・GitHub Pagesでの一般公開は未実施で別承認が必要。
- **旧ブランチ整理**：旧PoC資料の参照をmainに統一する文書修正を進行。旧 `docs/initial-project-overview` の削除完了は別途確認する。ローカルの未コミット変更は未確認・対象外。

## 次の一手

- [ ] 今回の参照先・状態記述の更新をmainへ反映し、旧資料ブランチを削除したか個別に確認する。
- [ ] 試遊を継続し、マナ温存・袋残数・カード使用の判断とバランスを評価する。
- [ ] 決定メモ内の合意事項と現行コードを照合し、承認済み内容だけをSPECへ正式に整理する。
- [ ] GitHub Pages一般公開案は公開前の履歴・権限・設定確認とユーザー承認後に着手する。

次の開発の重点はM1の戦闘PoC検証。M2以降の実装はまだ開始しない。
