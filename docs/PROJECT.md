# PROJECT — 継戦の王座（新規作り直し）の固有設定

> プロジェクトの設定・権限・メモの場所の正本。一般則は[WORKFLOW](WORKFLOW.md)、採用仕様は[SPEC](SPEC.md)。全体の開発段階と作業は[ROADMAP](ROADMAP.md)・[Issue](https://github.com/elizabeeeth555/throne-of-succession/issues)・PRを参照する。

## 1. 基本情報

- プロジェクト名：継戦の王座（Throne of Succession）
- 対象repo：`elizabeeeth555/throne-of-succession`（private）
- 目的：前回の自分が次回の敵になる、世代継承型ローグライクカードゲームを新たに作り直す。
- 最優先：マナ抽選・公開マナ袋・マナプールの判断が面白いかをバトルPoCで検証。継承・ラン全体・作品化は後工程。
- 技術・環境：React／Vite／TypeScriptの戦闘PoCを [PR #6](https://github.com/elizabeeeth555/throne-of-succession/pull/6) でmainへ導入済み。GitHub Actionsの状態は実際のCI履歴を参照。Unityへの移行時期は未確定。旧版 `roguelike-card-game` のコードや仕様を無条件で引き継がない。
- 公開・デプロイ：リポジトリはPrivate。Vercelのプレビュー閲覧・iPhoneからの表示はユーザー報告で、こちらから実機の操作全体は独立検証していない。GitHub Pages一般公開は未実施。**既存Vercel連携の自動デプロイは以下の承認済み例外**に従う。新たな一般公開・設定変更・手動デプロイは別承認。
- 資料入口：[docs/README.md](README.md) → [SPEC](SPEC.md)。

### 将来のUnity移行を見据えた実装方針（2026-11-18・confirmed）

- **基本方針：将来Unityへ移行する場合の手戻りを最小化するため、初期PoCから責務を明確に分け、部品として検証・交換できる構造で実装する。** これは今後のCodex依頼、設計レビュー、実装レビューで必ず考慮するプロジェクト固有の重要方針。
- 戦闘のルール・状態遷移・カード効果・マナ管理・ボスの判断を、React・DOM・画面描画など特定のUI環境から独立させる。UIや入力処理はコアロジックの公開された操作を呼び出す側として扱う。
- データ定義や保存・受け渡しの境界を明確にし、乱数や時刻などの外部依存を制御できる形にして、ブラウザを立ち上げなくても主要ルールを自動テストできるようにする。
- Unity移行時にTypeScriptソースをそのまま使用できることは前提とせず、**ゲームルール・データ表現・再現テストを移植しやすくする**。実際のエンジン選定、移行時期、技術的な接続方式は後で判断する。
- ただし、将来用の未使用クラス・インターフェース・汎用基盤を先行構築しない。現時点で必要な責務に応じた最小限の分割を優先し、既存コードの大規模な作り直しは変更範囲を明示して別途承認する。
- プロジェクト全体の段階・完了判断は[ROADMAP](ROADMAP.md)。実装方針の採用と、個別機能の仕様確定・実装許可は別の判断とする。

## 2. 安定したプロジェクト固有設定

- リポジトリは**Private**。旧版`roguelike-card-game`とは別の新規プロジェクトであり、旧コードや仕様を無条件に移さない。
- 共有テンプレートは[`elizabeeeth555/ai-dev-template`](https://github.com/elizabeeeth555/ai-dev-template)。**共通運用・規約はテンプレートmainが配布元**。今回のIssue駆動への移行は本repoの[作業ブランチ](https://github.com/elizabeeeth555/throne-of-succession/tree/docs/issue-driven-migration-20261120)で試行中であり、main・共通テンプレートへの新フローの反映は未実施。アプリ固有の追加制約はこのPROJECTにだけ記す。
- ChatGPT専用プロジェクトの指示文は2026-11-17にユーザーが設定したと報告。ChatGPTの設定画面そのものはGitHub連携から検証できない。新フローのmainマージ後、プロジェクト指示文も新しい参照方法へ更新する必要がある。
- 既存Vercel連携は有効な範囲で自動プレビュー／本番デプロイを行う（下の承認済み例外）。Vercelの設定変更・新たな一般公開は別承認。GitHub Pages一般公開は保留中。
- ローカルPCの未コミット・未追跡ファイルはGitHub接続では見られない。Codexが作業する際に別途保護・確認する。
- **プロジェクト全体の現在地を静的文書へ複製しない**。ROADMAPの目標とGitHubのopen Issue・PR・CI・main実コードを取得して判断する。

## 3. 記録の場所と移行時の保護

- **採用済み仕様**：`docs/SPEC.md`、独立した機能は`docs/features/*.md`。対象スコープと実装済み／未実装を区別し、機能別仕様と二重定義しない。
- **会話の持ち越し・未決事項**：`docs/MEMO.md`。作業の進捗、ブランチ、PRの状態はMEMOに記載しない。
- **MEMOの基準参照ref：`main`**。**移行中の未マージMEMO**は[Issue #21](https://github.com/elizabeeeth555/throne-of-succession/issues/21)から発見できる作業ブランチ[`docs/issue-driven-migration-20261120`](https://github.com/elizabeeeth555/throne-of-succession/blob/docs/issue-driven-migration-20261120/docs/MEMO.md)を参照する（main未反映の間のみ）。その後の別作業では、関連する既存Issue／PRに未マージMEMOの参照ブランチとリンクを残す。再開時は基準refと関連Issue／PRの未マージrefを照合し、mainだけの読取で「未決なし」と断定しない。
- **実行・検証・設計の作業管理**：[GitHub Issues](https://github.com/elizabeeeth555/throne-of-succession/issues)。PRとCIが実装・反映の事実の根拠。
- **全体目標・マイルストーン**：[ROADMAP](ROADMAP.md)。逐次の実装進捗は管理しない。
- 移行前の固定Inbox [Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2) と[`chore/decision-memo`の旧MEMO](https://github.com/elizabeeeth555/throne-of-succession/blob/chore/decision-memo/docs/MEMO.md)は**移行の確認が終わるまで保護**。旧ブランチをmainへ丸ごとマージしない。旧MEMO内容は新MEMO・SPEC・機能別正本・実行Issueへ選別して引き継ぐ。
- この運用変更は[Issue #21](https://github.com/elizabeeeth555/throne-of-succession/issues/21)で管理。**作業ブランチに新ルールがあることとmain反映は別**。PR作成・マージ・古いIssue／ブランチの削除はそれぞれ別承認。

## 4. GitHub操作と承認

| 操作 | 許可の境界 |
|---|---|
| 読取・調査・提案・レビュー | 接続可能な範囲で可 |
| MEMOの会話引き継ぎ更新 | GitHubの最新資料・採否を照合し、権限がある専用ブランチとファイルだけ編集。旧固定Inboxは更新しない |
| 作業Issue作成・開発資料の更新 | 対象・範囲の承認に従い、Issueを登録し、許可された専用ブランチにcommit/push。PR作成・マージは各操作ごとに明示承認 |
| 仕様の意味変更・PoC実装・他ブランチへの書込 | 対象・範囲・書込先を個別承認 |
| PR作成・PRクローズ、マージ、main直接push | 各操作ごとに明示承認 |
| 既存Vercel連携による自動デプロイ | **2026-11-19ユーザー承認済みの恒常方針**。適切に承認された作業ブランチへのPush・PR更新・mainマージにより、**既存連携設定のままVercelのプレビュー／本番自動デプロイが起きることについて、追加のデプロイ承認は不要**。PR作成・マージ・コード変更・Pushの個別承認ルール自体は引き続き適用する。自動デプロイが成功したか、公開先で動作するかは別途検証し、未確認を成功扱いしない |
| 新規公開・手動デプロイ・デプロイ設定変更・課金 | **別途明示承認が必要**。GitHubのPrivate→Public化、GitHub Pagesの新規公開、Vercelの新規サイト／配信先追加・連携設定変更、環境変数／秘密情報の変更、手動再デプロイ、課金や破壊的操作は自動デプロイ許可に含めない |
| ブランチ削除・force push・破壊的変更 | 原則禁止。対象を特定した別承認が必要 |

## 5. 再開時の判断

- 直前の会話で次に決めること：**mainのPROJECTでMEMO基準refを確認し、関連Issue／PRの未マージMEMO参照先も調べる** → 対象refのMEMO → SPEC → 関連Issueを照合。
- プロジェクト全体で次にやること：ROADMAPの目標 → open Issue → 関連PR・CI・mainを取得。
- 実装・文書変更の前に、GitHub上の正本と未マージ成果・権限を照合。情報が取れない場合は未確認とし、危険な操作は停止。
