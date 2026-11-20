---
name: docs-consistency
description: SPEC・MEMO・ROADMAP・GitHub Issue/PRの記述がずれていないか確認し、statusなしで現在地を再現する時に使用。
---

# 情報管理の整合性チェック

1. `docs/README.md`・`docs/PROJECT.md`・`docs/WORKFLOW.md`を読み、最新mainと対象ブランチを実取得する。
2. **採用済み仕様**はSPEC／機能別正本、**未決の議論**はMEMO、**長期目標**はROADMAP、**実行タスク**はopen Issue、**実装／レビュー／マージ状況**はPR・CI・Gitから確認する。チャット記憶・旧statusだけで採否を決めない。
3. WORKFLOWの最小フォーマットに従い、SPECの不変ID・対象スコープと「実装済み／未実装」、Issueの仕様ID・固定SHAリンク、MEMOの案・未決・次、ROADMAPの目標・完了条件を確認。同一数値の二重定義、SPECとコードの実装状態の齟齬、古い試遊値、PRのマージ誤記、参照切れ、Issueの重複・依存を点検する。
4. **「前回の壁打ちの続き」**はMEMO＋関連SPEC・Issue、**「プロジェクト全体の次の一手」**はROADMAP＋open Issue＋PRで別々に復元できるか実演する。
5. 判断が曖昧なときは問題と候補を報告するだけで、勝手に仕様を確定・更新しない。修正が承認された範囲のみ、最新SHAを確認して専用ブランチへ反映する。
6. `docs/status.md`や固定Inboxの索引を再作成・更新しない。実行ログやCIの要約を別の文書に増やさない。

**出力**：根拠付きの不整合一覧、各修正先の正本、復元した2種類の次の作業、残る未確認事項。
