---
name: issue-implementation
description: CodexがGitHub Issue番号を指示されて実装・テストを進める時に使用。Issue原文から作業範囲と完了条件を取得する。
---

# GitHub Issueから安全に実装する

1. **対象repoとIssue番号の原文をGitHubから取得**する。Private Issueを取得できなければ推測・記憶・過去プロンプトから実装せず、アクセス確認が必要だと報告して停止。
2. `AGENTS.md`→`docs/PROJECT.md`→`docs/WORKFLOW.md`→`docs/CODING_STANDARDS.md`→Issueの参照SPEC／機能別正本を読む。最新main、既存PR、関連作業ブランチ、ローカル未コミット／未追跡成果を保護確認する。
3. Issueの**採用済み変更・受入条件・対象外・依存**を抜き出し、実装許可の対象／操作範囲を確認。Issue作成自体は書込許可ではない。曖昧・矛盾・未承認の仕様判断が必要なら着手を止めて確認する。
4. 許可された**専用ブランチ**で必要最小限の変更を行う。新仕様により旧SPECが変わる場合は、Issueの承認根拠に基づき**コードとSPECを同じ作業ブランチで整合**させる。
5. 規約に基づきlint・型・テスト・buildなど対象に必要な検証を実施し、成功／失敗／未実施／実機未確認を分ける。許可範囲で日本語commit・pushする。
6. Issueまたはユーザーへの報告に、作業ブランチ・commit SHA・変更要約・実行したテスト・残るリスクを書く。**`docs/status.md`やMEMOにPR作成／マージ未実施を記録しない**。
7. **PR作成、マージ、main直接push、公開、課金、ブランチ削除は別の明示承認があるまで実行しない**。

**出力**：Issueとの対応、SHA、実施した検証、未完了・未確認、次に必要な承認。
