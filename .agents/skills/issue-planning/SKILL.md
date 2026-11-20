---
name: issue-planning
description: GitHub Issueを作業指示の正本として作る・レビューする時に使用。壁打ちの承認事項を実行可能な1タスクに整理する。
---

# Issueを実行可能な作業指示にする

1. `AGENTS.md`、`docs/PROJECT.md`、`docs/WORKFLOW.md`、対象の`docs/SPEC.md`または`docs/features/*.md`、最新main、関連するopen Issue／PRを確認する。
2. 合意した仕様と単なる候補・保留案を分離し、**1Issue＝1つの検証可能な目的**で起案する。必要なら「設計」「実装」「検証」を別Issueにする。
3. `.github/ISSUE_TEMPLATE/work-item.md`の項目に沿い、目的、変更内容、完了条件、対象外、依存、正本パスと参照SHA、関連する承認の根拠を記載する。旧SPECと違う採用変更は差分を明示する。
4. 既存Issueの重複がないか確かめ、**ユーザーから対象と登録範囲の許可がある場合だけ**Issueを作成する。登録後は番号・URL・内容を再取得して確認する。
5. Issue作成を実装・環境設定・PR・マージの承認と解釈しない。未決事項は短い`docs/MEMO.md`へ残すが、Issue本文を二重コピーしない。

**出力**：IssueのURL、決まった作業範囲、未決・依存、実施していない操作。
