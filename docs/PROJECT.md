# PROJECT — 継戦の王座（新規作り直し）の固有設定

> プロジェクトの設定・権限・メモの場所の正本。一般則は [WORKFLOW](WORKFLOW.md)、現在地は [status](status.md)、採用仕様は [SPEC](SPEC.md)。

## 1. 基本情報

- プロジェクト名：継戦の王座（Throne of Succession）
- 対象repo：`elizabeeeth555/throne-of-succession`（private）
- 目的：前回の自分が次回の敵になる、世代継承型ローグライクカードゲームを新たに作り直す。
- 最優先：マナ抽選・公開マナ袋・マナプールの判断が面白いかをバトルPoCで検証。継承・ラン全体・作品化は後工程。
- 技術・環境：現時点でmainにゲーム実装コードやCIなし。技術選定・公開先は未確定。旧版 `roguelike-card-game` のコードや仕様を無条件で引き継がない。
- 公開・デプロイ：未確認。mainマージと自動公開を混同せず、公開連動を重要操作前に確認する。
- 資料入口：[docs/README.md](README.md) → [SPEC](SPEC.md)。

## 2. 導入状態（2026-11-17確認）

- ステージ：**setup**。共通フローはmain反映済み、固定Inbox・メモ専用ブランチ設置済み。**この設定更新のmain反映が未完了**のため、全体のactive判定は保留。
- 共通テンプレート：`elizabeeeth555/ai-dev-template`、参照SHA `08d4a08de1a551c955e831e792e3745e515d7cf5`。
- 共通フロー導入：[PR #1](https://github.com/elizabeeeth555/throne-of-succession/pull/1) はユーザー承認後にmainへマージ済み。マージコミット `0c3151e95d26d9e10fa9d6a316cf60c8959e5b44`。
- 今回の初期設定ブランチ：`chore/initialize-workflow-20261117`。PROJECT・status・README類の記録更新を行う。**PR作成・マージは別承認**。
- PoC資料の既存ブランチ：[`docs/initial-project-overview`](https://github.com/elizabeeeth555/throne-of-succession/tree/docs/initial-project-overview)、確認時SHA `8e5b6786d39dc6459e8b225cdfa558696aa153fc`。戦闘・UI草案とレビュー待ちの実装暫定案を保持し、今回の作業では変更・マージしない。
- ChatGPTプロジェクト指示文：**ユーザーが設定完了を報告（2026-11-17）**。実際のプロジェクト設定画面の値は相談AIから直接検証できないため、確認根拠はユーザー報告。
- ローカル未コミット／未追跡成果：GitHub接続からは未確認。操作・削除対象外。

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
| 初期設定資料の更新 | 今回の依頼により `chore/initialize-workflow-20261117` へのcommit/pushまで。PR作成・マージは別承認 |
| 仕様の意味変更・PoC実装・他ブランチへの書込 | 対象・範囲・書込先を個別承認 |
| PR作成・PRクローズ、マージ、main直接push | 各操作ごとに明示承認 |
| 公開・デプロイ・設定変更・課金 | 各操作ごとに明示承認 |
| ブランチ削除・force push・破壊的変更 | 原則禁止。対象を特定した別承認が必要 |

## 5. 次工程

- 今回の設定資料差分をレビューし、別承認でPR作成、さらに別承認でmainにマージ。
- ChatGPT指示文はユーザーが設定完了と報告済み。今後の仕様・権限更新時はGitHub正本との整合を確認する。
- 参照関係・Inbox・メモ書込先・権限・main反映を確認した後、全体ステージを `active` に変更。
- 別件でPoC草案をレビュー。採用済みの仕様とレビュー待ちの暫定案を混同せず正本化する。
