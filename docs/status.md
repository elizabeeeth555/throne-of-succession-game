# 現在の開発状態

> 現在地のスナップショット。仕様は [SPEC](SPEC.md)、固有設定と権限は [PROJECT](PROJECT.md)、運用は [WORKFLOW](WORKFLOW.md)。

## 目的

- 『継戦の王座』の新規戦闘PoCで、マナ抽選・公開マナ袋・マナプールの意思決定が面白いかを検証する。
- 共通AI開発フローの初期化から、既存PoC資料のレビュー・正式仕様化へ移行する。

## 実際に確認した状態（2026-11-17）

- **開発フロー：active移行準備完了**。導入[PR #1](https://github.com/elizabeeeth555/throne-of-succession/pull/1)と設定[PR #3](https://github.com/elizabeeeth555/throne-of-succession/pull/3)はmainマージ済み。確認時main `9dfb8c7c068f217811d8e9fc55e402ea10b8bef5`。**この状態更新のmain反映後にactiveとする**。
- **固定Inbox：[Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2) はopen**、未処理メモは0件。
- **単一MEMO**：`chore/decision-memo` ブランチの `docs/MEMO.md`。確認時mainと同じHEAD `9dfb8c7c068f217811d8e9fc55e402ea10b8bef5`。相談AIが唯一の書込担当で、Issue #2は索引のみ。
- **ChatGPTプロジェクト指示文**：ユーザーが2026-11-17に設定完了と報告。設定画面の実値はAIから直接検証できない。
- **ブランチ整理**：main・メモ専用・`docs/initial-project-overview` の3本を保持（作業用の本更新ブランチは別）。開いているPRは本更新の作成前には0件。
- **PoC資料**：`docs/initial-project-overview`（確認時 `8e5b6786d39dc6459e8b225cdfa558696aa153fc`）に戦闘・UI・実装暫定案があり、main未反映。採用済み項目とレビュー待ちの暫定案が混在。
- **ゲームコード・CI**：main未導入。自動テスト未実施。**公開・デプロイ・実機確認**：未確認。

## 未完了・次の一手

- [ ] 本状態更新を差分レビューし、別途マージ承認後にmainへ反映。反映を確認してactive化を完了と扱う。
- [ ] PoC暫定仕様案をレビューし、承認された内容だけ仕様正本へ移す。実装用のWork Item化・Codex依頼はその後。
- [ ] PoC実装開始時に、技術構成・CI・テスト範囲を決める。

次の作業：PoC仕様ブランチのレビュー。未承認数値やターン処理の草案を勝手に確定しない。
