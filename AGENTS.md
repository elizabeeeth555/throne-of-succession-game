# AIエージェント向け入口

アプリの目的・仕様・権限を本ファイルで再定義しない。各資料の役割は[資料索引](docs/README.md)。場面ごとに次を読む（「＋」は「常に」に足すもの）。

| 場面 | 読むもの |
|---|---|
| 常に | 本ファイル→[PROJECT](docs/PROJECT.md)→[WORKFLOW](docs/WORKFLOW.md)（核。付録は場面ごと） |
| 壁打ち・Issue準備 | ＋WORKFLOW付録の[spec-issue](docs/workflow/spec-issue.md)・[memo](docs/workflow/memo.md)・[資料索引](docs/README.md)・[MEMO](docs/MEMO.md)・[SPEC](docs/SPEC.md)（必要なら[ROADMAP](docs/ROADMAP.md)）・[Issueテンプレート](.github/ISSUE_TEMPLATE/work-item.md) |
| 実装 | ＋WORKFLOW付録の[process](docs/workflow/process.md)・[CODING_STANDARDS](docs/CODING_STANDARDS.md)・対象Issueの原文と承認範囲・固定SHAのSPEC（参照する仕様があるIssueだけ）・[PRテンプレート](.github/PULL_REQUEST_TEMPLATE.md)。MEMOは参照しない（[権限「役割別の制約」](docs/WORKFLOW.md#役割別の制約)） |
| レビュー | ＋CODING_STANDARDS（§11 品質ゲート）・[REVIEW_FORMAT](docs/REVIEW_FORMAT.md)・対象Issue・固定SHAと最新のSPEC（参照する仕様があるIssueだけ）・PRの差分とCI。MEMOは参照しない（[権限「役割別の制約」](docs/WORKFLOW.md#役割別の制約)） |
| マージ・ブランチ操作 | ＋WORKFLOW付録の[process](docs/workflow/process.md)（工程8とGit・PR・ブランチ・公開の保護） |
| 新規立ち上げ・既存repoへの導入だけ | ＋[BOOTSTRAP](docs/BOOTSTRAP.md)・WORKFLOW付録の[maintenance](docs/workflow/maintenance.md)と、そこから指定される資料 |
| 全体の次の作業 | ＋ROADMAP・open Issue・関連PR・CI |

- **議論の再開・全体の次の作業**：[WORKFLOW「再開の手順」](docs/WORKFLOW.md#再開の手順)に従う。mainだけ見て未決事項なしと断定しない。
- **実装依頼**：対象Issueの原文と承認範囲は常に、固定SHAの仕様・対象スコープは参照する仕様があるIssueだけ、実装AIが実取得する。取得できなければ停止。
- **変更前**：最新main、関係ブランチ・PR、変更対象SHA、ローカル未コミット成果（見られる場合）、操作権限、公開影響を確認。無断stash・reset・force pushは行わない。
- **権限（安全の要約。正本は[WORKFLOW「権限」](docs/WORKFLOW.md#権限)）**：承認された範囲の外には書き込まない／作業ブランチからPRを作成したらそこで停止してレビューを待つ／マージはレビューOKとユーザーの依頼の範囲で（仕様変更・承認ルール変更・公開を伴うPRはPRごとの明示承認）／main直接push・公開・`memo/*`以外のブランチ削除などはそれぞれ別の明示承認／正本・Issue・権限を取得できなければ停止する。
- **共通資料の照合**：共通資料（WORKFLOW・BOOTSTRAP・規約・テンプレート類）と共通テンプレート（elizabeeeth555/ai-dev-template）最新mainとの照合は、導入時とテンプレート更新時だけ行う。差分は報告し、承認なしに既存プロジェクトへ適用しない。通常の作業ではrepo内の資料を使う。
- **記録**：何をどこに書くかは[資料索引](docs/README.md)、廃止したstatus・固定Inboxの扱いはWORKFLOW付録の[maintenance](docs/workflow/maintenance.md)に従う。

[共通Skills](.agents/skills/)は利用可能な環境だけで使う。使えなければWORKFLOWに従い手動で進め、Skill起動済みと装わない。
