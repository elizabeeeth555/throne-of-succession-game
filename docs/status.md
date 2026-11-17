# 現在の開発状態

> 現在地のスナップショット。仕様は [SPEC](SPEC.md)、固有設定と権限は [PROJECT](PROJECT.md)、運用は [WORKFLOW](WORKFLOW.md)。

## 目的

- 『継戦の王座』の新しい戦闘PoCで、色マナ管理の面白さを検証する。
- まず共通開発フローの初期設定を完了し、既存PoC資料のレビューと実装に引き継ぐ。

## 確認した状態（2026-11-17）

- **共通フロー：main反映済み**。[PR #1](https://github.com/elizabeeeth555/throne-of-succession/pull/1) をマージ、基準コミット `0c3151e95d26d9e10fa9d6a316cf60c8959e5b44`。
- **固定Inbox：[Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2) 設置済み**。未処理メモ0件。
- **メモ専用ブランチ：`chore/decision-memo` 設置済み**。本体はこのブランチの `docs/MEMO.md`。書込は相談AIを単一ライターとし、Issue索引と順序付き同期。
- **設定資料更新：`chore/initialize-workflow-20261117` で作業**。この変更はmain未反映。PR作成はユーザー承認済み、マージ未実施。
- **既存PoC資料：** `docs/initial-project-overview` (確認時 `8e5b6786d39dc6459e8b225cdfa558696aa153fc`) にあり、main未反映。確定部分と未承認の暫定案が混在。
- ゲームコード・CI：mainに未導入。コードテスト未実施、資料リンクは別途検証。
- 公開・デプロイ・実機：未確認。今回の作業対象外。
- ChatGPTプロジェクト指示文：**ユーザーが設定完了と報告**（2026-11-17）。プロジェクト設定画面の実値は相談AIから直接検証できない。

## 未完了

- [ ] 設定資料のPRレビュー → 別承認でmainへマージ
- [x] ChatGPTプロジェクトの専用指示文をユーザーが設定（本人報告）
- [ ] 一連の参照を再取得し、全体ステージ `active` の確認
- [ ] PoC暫定仕様案のユーザーレビュー・採用可否の整理

## 次の一手

- `chore/initialize-workflow-20261117` の初期設定差分をPRでレビューし、マージは別承認後に実施する。
