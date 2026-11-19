# PROJECT — 継戦の王座（新規作り直し）の固有設定

> プロジェクトの設定・権限・メモの場所の正本。一般則は [WORKFLOW](WORKFLOW.md)、現在地は [status](status.md)、採用仕様は [SPEC](SPEC.md)。

## 1. 基本情報

- プロジェクト名：継戦の王座（Throne of Succession）
- 対象repo：`elizabeeeth555/throne-of-succession`（private）
- 目的：前回の自分が次回の敵になる、世代継承型ローグライクカードゲームを新たに作り直す。
- 最優先：マナ抽選・公開マナ袋・マナプールの判断が面白いかをバトルPoCで検証。継承・ラン全体・作品化は後工程。
- 技術・環境：React／Vite／TypeScriptの戦闘PoCを [PR #6](https://github.com/elizabeeeth555/throne-of-succession/pull/6) でmainへ導入済み。GitHub Actionsのmain／作業ブランチへの導入状況は [status](status.md) を参照。Unityへの移行時期は未確定。旧版 `roguelike-card-game` のコードや仕様を無条件で引き継がない。
- 公開・デプロイ：リポジトリはPrivate。Vercelのプレビュー閲覧・iPhoneからの表示はユーザー報告で、こちらから実機の操作全体は独立検証していない。GitHub Pages一般公開は未実施。**既存Vercel連携の自動デプロイは以下の承認済み例外**に従う。新たな一般公開・設定変更・手動デプロイは別承認。
- 資料入口：[docs/README.md](README.md) → [SPEC](SPEC.md)。

### 将来のUnity移行を見据えた実装方針（2026-11-18・confirmed）

- **基本方針：将来Unityへ移行する場合の手戻りを最小化するため、初期PoCから責務を明確に分け、部品として検証・交換できる構造で実装する。** これは今後のCodex依頼、設計レビュー、実装レビューで必ず考慮するプロジェクト固有の重要方針。
- 戦闘のルール・状態遷移・カード効果・マナ管理・ボスの判断を、React・DOM・画面描画など特定のUI環境から独立させる。UIや入力処理はコアロジックの公開された操作を呼び出す側として扱う。
- データ定義や保存・受け渡しの境界を明確にし、乱数や時刻などの外部依存を制御できる形にして、ブラウザを立ち上げなくても主要ルールを自動テストできるようにする。
- Unity移行時にTypeScriptソースをそのまま使用できることは前提とせず、**ゲームルール・データ表現・再現テストを移植しやすくする**。実際のエンジン選定、移行時期、技術的な接続方式は後で判断する。
- ただし、将来用の未使用クラス・インターフェース・汎用基盤を先行構築しない。現時点で必要な責務に応じた最小限の分割を優先し、既存コードの大規模な作り直しは変更範囲を明示して別途承認する。
- 具体的な段階計画の**草案**は [ROADMAP](ROADMAP.md) を参照。この実装方針のconfirmedとロードマップ草案のtentativeは別の判断とする。

## 2. 導入・開発状態（2026-11-18確認）

- ステージ：**active**。共通フローと固定Inbox・専用MEMOの運用をmainへ導入済み（[PR #1](https://github.com/elizabeeeth555/throne-of-succession/pull/1)、[PR #3](https://github.com/elizabeeeth555/throne-of-succession/pull/3)、[PR #4](https://github.com/elizabeeeth555/throne-of-succession/pull/4)）。
- 共通テンプレート：`elizabeeeth555/ai-dev-template` を参照。コーディング規約は [PR #7](https://github.com/elizabeeeth555/throne-of-succession/pull/7) でmainへ導入済み。
- 世界観：旧版の王座・災厄・世代継承を **tentative** として [PR #5](https://github.com/elizabeeeth555/throne-of-succession/pull/5) で `docs/SPEC.md` に反映。正式な物語実装は未実施。
- 戦闘PoC：マナ抽選・公開マナ袋・プール・戦闘UIを [PR #6](https://github.com/elizabeeeth555/throne-of-succession/pull/6) でmainに反映。仮バランスの実装を、恒久的な正式戦闘仕様と混同しない。
- 段階計画：M0〜M6の [ROADMAP](ROADMAP.md) は **tentative**（[PR #8](https://github.com/elizabeeeth555/throne-of-succession/pull/8)）。Unity移行時の手戻りを減らす責務分離方針は、上記第1節に **confirmed** として記載済み。
- PoC資料管理：旧 `docs/initial-project-overview` はmainへの統合後に削除確認済み。戦闘PoCの確定ルール・仮数値・保留案は [SPEC](SPEC.md) に一本化。旧案と撤回案の詳細はGit履歴で追える。
- 固定Inbox：[Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2) はopen。最新決定メモの本体は `chore/decision-memo` の `docs/MEMO.md`。相談AIが単一ライター。
- ChatGPTプロジェクト指示文：ユーザーが2026-11-17に設定完了と報告。こちらから画面の設定値を直接検証することはできない。
- ローカルの未コミット／未追跡成果：GitHub接続からは未確認。操作・削除対象外。

## 3. 固定Inboxと単一MEMO

- 固定Inbox：**[Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2)**（未処理メモのID・採否・同期状態・件名・本体リンクだけを置く）。
- 唯一のメモ本体：[`docs/MEMO.md`](https://github.com/elizabeeeth555/throne-of-succession/blob/chore/decision-memo/docs/MEMO.md)。継続書込ブランチは **`chore/decision-memo`**。mainの同名ファイルではなく、このブランチを読む。
- 継続ライター：**相談AI（ChatGPT）を単一ライター**とし、ユーザーが2026-11-17に初期設定を委任した範囲で、この専用ブランチの `docs/MEMO.md` とIssue #2本文索引の同期に限って更新を扱う。同時並行の複数AIライターを許容しない。
- メモ初期状態：**未処理0件**、最初のIDは `M-001`。既存PoCブランチの未承認案を自動でconfirmedにしない。
- 更新手順：最新MEMO（blob SHA）・Issue #2本文・関係する正本・関連ブランチを再取得 → IDや採用根拠を照合 → `docs/MEMO.md` を最新blob SHAで更新・再取得 → Issue #2本文索引を再構築・更新・再取得。失敗・競合時は停止して復旧。
- 採否：`confirmed/tentative/needs-decision/rejected`。同期：`pending/branch-ready/reflected/withdrawn`。決定を正式仕様に採用するにはその内容の明示承認が必要。
- 消し込み：main正本（または事前承認した継続管理先）への反映を確認したIDだけ対象にする。単にブランチへ書いた時点では削除しない。
- このライターの許可は**PoCの仕様変更・別ファイル編集・main直接push・PR作成・マージ・公開の権限を与えない**。連携ツールが使えない場合に書込できると装わない。

## 4. GitHub操作と承認

| 操作 | 許可の境界 |
|---|---|
| 読取・調査・提案・レビュー | 接続可能な範囲で可 |
| `chore/decision-memo` 上の `docs/MEMO.md` とIssue #2本文索引 | 第3節の単一ライターと最新確認・記録ルールの範囲のみ可 |
| 開発資料の更新 | 依頼された範囲を専用ブランチで変更・commit/push。PR作成とマージは各操作ごとに明示承認 |
| 仕様の意味変更・PoC実装・他ブランチへの書込 | 対象・範囲・書込先を個別承認 |
| PR作成・PRクローズ、マージ、main直接push | 各操作ごとに明示承認 |
| 既存Vercel連携による自動デプロイ | **2026-11-19ユーザー承認済みの恒常方針**。適切に承認された作業ブランチへのPush・PR更新・mainマージにより、**既存連携設定のままVercelのプレビュー／本番自動デプロイが起きることについて、追加のデプロイ承認は不要**。PR作成・マージ・コード変更・Pushの個別承認ルール自体は引き続き適用する。自動デプロイが成功したか、公開先で動作するかは別途検証し、未確認を成功扱いしない |
| 新規公開・手動デプロイ・デプロイ設定変更・課金 | **別途明示承認が必要**。GitHubのPrivate→Public化、GitHub Pagesの新規公開、Vercelの新規サイト／配信先追加・連携設定変更、環境変数／秘密情報の変更、手動再デプロイ、課金や破壊的操作は自動デプロイ許可に含めない |
| ブランチ削除・force push・破壊的変更 | 原則禁止。対象を特定した別承認が必要 |

## 5. 次工程

- [SPEC](SPEC.md) のmain反映を確認した戦闘仕様の短期メモは、Git履歴を残して消し込む。残る検証課題は [status](status.md) とSPECの保留項目を参照する。
- 当面は [ROADMAP](ROADMAP.md) のM1「戦闘PoCの面白さ検証」を進める。試遊を通じ、マナ抽選・袋・プール・カードの判断とバランスを評価する。
- 決定メモで合意した戦闘仕様と実装の差分を確認し、採用済み内容だけを [SPEC](SPEC.md) または必要な機能別正本へ整理する。草案を自動で確定扱いしない。
- GitHub Pagesでの一般公開案は、Private→Publicの影響・ブランチや履歴の公開範囲を確認し、別途承認を得て進める。
