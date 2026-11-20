# AIエージェント向け資料入口

本ファイルは**どの正本を読むかだけ**を示す。仕様・数値・進捗・権限はここに重複記載しない。

## 作業開始・再開時

1. 対象repoの最新main、関連する作業ブランチ・open Issue・PR、可能ならローカル未コミット／未追跡成果を実際に確認する。未確認は未確認と報告する。
2. [docs/README](docs/README.md)で責務と参照順を確認し、[PROJECT](docs/PROJECT.md)で権限・公開影響、[WORKFLOW](docs/WORKFLOW.md)で作業工程を読む。
3. **全体の「次に何をする？」**は[ROADMAP](docs/ROADMAP.md)＋対象repoのopen Issue＋関連PR／CIを取得して判断。
4. **直前の壁打ちの続き**は、mainの[PROJECT](docs/PROJECT.md)でMEMO基準refを確認し、**関連Issue／PRから未マージMEMOの作業ブランチを発見**して、そのrefの[MEMO](docs/MEMO.md)＋[SPEC](docs/SPEC.md)または機能別正本＋関連Issueを照合。mainのMEMOだけを読んで未決事項なしと断言しない。採否とmain反映を混同しない。
5. **Codexでの実行**はIssue原文と参照SPECの**固定SHA・対象スコープ・作業ブランチ・受入条件**を確認する。取得できなければ実装に進まない。

## 変更・レビュー時

- コード変更・設計・レビューは[CODING_STANDARDS](docs/CODING_STANDARDS.md)を適用し、仕様変更とコード変更を一致させる。
- 定型工程では、実行環境で利用できる場合に[共通Skills](.agents/skills)を使用する。Skillの認識・実行は利用時に確認し、Skillによって新しい承認権限が生じるわけではない。
- 着手／PR作成／マージ／公開／main直接push／ブランチ削除は**別の許可**。Issue作成・仕様採用だけでは他の操作が許可されたことにならない。
- 変更対象の最新SHAと未マージ成果を保護する。結果はIssue・PR・CIに記録し、status等の進捗スナップショットを作成・更新しない。
- GitHubを参照できない重要操作は停止。チャット記憶だけで状態や完了を断言しない。
