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
- **戦闘仕様の整理**：[SPEC](SPEC.md) に確定ルール・v0.2試遊値・保留案を一本化。旧PoC草案3件の削除履歴はGitに残る。
- **記録**：固定Inboxは [Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2)。短期メモ本体は `chore/decision-memo` の `docs/MEMO.md`（mainの同名ファイルは最新版ではない）。
- **検証（main）**：基準コミット `cb14e483` は旧構成で、GitHub Actions導入前。旧版19件のテストとブラウザ試験の成功は実装側の報告であり、こちらの独立再実行結果ではない。
- **リファクタリング（main未反映）**：`refactor/battle-architecture`（`38926af`）で戦闘コア・React UIを分割し、GitHub Actions・テストを追加。2026-11-18の [CI](https://github.com/elizabeeeth555/throne-of-succession/actions/runs/44303280157) でlint／typecheck／29件のテスト／build成功。本番依存監査0件・Critical0件、開発依存のHigh警告11件は継続調査。PRは未作成、マージ未実施。
- **手動検証**：リファクタリング後のブラウザ実操作は未確認。iPhone表示とVercelプレビューの利用は旧PoCのユーザー報告であり、今回の実機検証を意味しない。
- **公開**：GitHubリポジトリはPrivate。Public化・GitHub Pagesでの一般公開は未実施で別承認が必要。
- **ブランチ整理**：旧 `docs/initial-project-overview` と参照整理ブランチは削除確認済み。ローカルの未コミット変更は未確認・対象外。

## プレイ計測・第1段階（2026-11-19）

- `feat/play-telemetry-local` にイベント生成・戦闘別localStorage保存・JSON一括出力・確認付き削除・集計・テストを実装。基準mainは `fd613a9`（既にSTEP 1斬撃6を含む）。戦闘ルール・AI・バランスブランチは変更していない。
- 正式仕様は [プレイ計測](features/play-telemetry.md)。レビュー前・main未反映。外部送信・友人向け同意・サーバー保存・iPhone実機確認は未実施。

## 次の一手

- [ ] 戦闘ルール関連の短期メモをmainの [SPEC](SPEC.md) と照合し、反映済み項目をGit履歴を保持して消し込む。
- [ ] 試遊を継続し、マナ温存・袋残数・カード使用の判断とバランスを評価する。
- [ ] [SPEC](SPEC.md) と作業ブランチのコード・テストの整合性を継続確認。残袋1〜2個の補充テストはブランチで追加済み。試遊の仮数値は未確定のまま評価する。
- [ ] `refactor/battle-architecture` のPCブラウザで基本操作（カード／増幅キャンセル／マナ保存／ボス抽選・進行／勝敗／再戦）を確認し、最新CIと差分を照合してPR・マージの承認を別々に得る。
- [ ] GitHub Pages一般公開案は公開前の履歴・権限・設定確認とユーザー承認後に着手する。

次の開発の重点はM1の戦闘PoC検証。M2以降の実装はまだ開始しない。
