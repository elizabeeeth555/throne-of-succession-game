---
name: issue-planning
description: GitHub Issueを作業指示の正本として作る・レビューする時に使用。壁打ちの承認事項を実行可能な1タスクに整理する。
---

# Issueを実行可能な作業指示にする

1. `AGENTS.md`、`docs/PROJECT.md`、`docs/WORKFLOW.md`、対象の`docs/SPEC.md`または`docs/features/*.md`、最新main、関連するopen Issue／PRを確認する。
2. 合意した仕様と単なる候補・保留案を分離し、**1Issue＝1つの検証可能な目的**で起案する。必要なら「設計」「実装」「検証」を別Issueにする。
3. `docs/workflow/spec-issue.md`（仕様の固定参照・Issueの必須構成）・`docs/workflow/process.md`（設計Issue・小修正の扱い）とIssueテンプレートに従う。**新規・変更した仕様を伴う実装Issueだけ**、承認済みブランチでSPEC（未実装）を先にcommit・pushしてから固定参照を付ける。仕様変更のない既存仕様の修正は既存SPECの固定SHAを参照するだけでよい。
4. 既存Issueの重複がないか確かめ、**ユーザーから対象と登録範囲の許可がある場合だけ**Issueを作成する。登録後は番号・URL・内容を再取得して確認する。
5. **権限**（正本：[WORKFLOW「権限」](../../../docs/WORKFLOW.md#権限)）：**Issue作成は実装・環境設定・マージの承認ではない**。未決事項は短い`docs/MEMO.md`へ残す（[WORKFLOW付録「MEMOの運用」](../../../docs/workflow/memo.md#memoの運用)）。

**出力**：IssueのURL、決まった作業範囲、未決・依存、実施していない操作。
