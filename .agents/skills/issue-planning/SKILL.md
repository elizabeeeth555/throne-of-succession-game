---
name: issue-planning
description: GitHub Issueを作業指示の正本として作る・レビューする時に使用。壁打ちの承認事項を実行可能な1タスクに整理する。
---

# Issueを実行可能な作業指示にする

1. `AGENTS.md`、`docs/PROJECT.md`、`docs/WORKFLOW.md`、対象の`docs/SPEC.md`または`docs/features/*.md`、最新main、関連するopen Issue／PRを確認する。
2. 合意した仕様と単なる候補・保留案を分離し、**1Issue＝1つの検証可能な目的**で起案する。必要なら「設計」「実装」「検証」を別Issueにする。
3. `docs/WORKFLOW.md`とIssueテンプレートに従う。**新規・変更した仕様を伴う実装Issueだけ**、承認済みブランチでSPEC（未実装）を先にcommit・pushし、GitHubで**40桁SHA**を固定確認する。仕様変更のない既存仕様の修正は**既存SPECの固定SHAを参照するだけ**でよく、SPECの再コミットは不要。設計・調査・文書整理など参照仕様がないIssueは「SPEC未作成／該当なし：理由」とMEMO等を記す。Issueには目的・範囲・完了条件・対象外・**該当時のみ仕様ID＋スコープ＋正本パス＋固定SHAのURL＋作業ブランチ**を記載し、仕様本文は複写しない。
4. 既存Issueの重複がないか確かめ、**ユーザーから対象と登録範囲の許可がある場合だけ**Issueを作成する。登録後は番号・URL・内容を再取得して確認する。
5. Issue作成を実装・環境設定・PR・マージの承認と解釈しない。未決事項は短い`docs/MEMO.md`へ残すが、Issue本文を二重コピーしない。

**出力**：IssueのURL、決まった作業範囲、未決・依存、実施していない操作。
