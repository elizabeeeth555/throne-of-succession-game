# 配布物と廃止した仕組み（WORKFLOW付録）

> WORKFLOW（[核](../WORKFLOW.md)）の付録。場面に応じて読む。承認と操作権限は核の「[権限](../WORKFLOW.md#権限)」が正本。

## 配布物の区別

**配布物の区別**：`WORKFLOW`・`BOOTSTRAP`・`CODING_STANDARDS`・Issue／PRテンプレート・共通Skills・Claude Code用の設定（`CLAUDE.md`・`.claude/`）は**完全共通**。`AGENTS`・`docs/README`は**共通の書式をもとに参照先だけ個別化**。アプリREADME・`PROJECT`・`SPEC`・`MEMO`・`ROADMAP`・機能別仕様は**アプリ固有**。共通資料の改訂は共通テンプレートmainで正式採用してから、既存repoへ差分を確認して個別導入する。GitHubのテンプレート複製後に自動同期されるものではない。

## 廃止した仕組み

**`docs/status.md`と固定Inbox索引の仕組みは廃止した**（この段落が正本）。新規作成・更新をせず、旧ファイル・旧Issueが残っていても正本として参照しない。移行前の履歴は保護する。
