# MEMO — 未反映の短期記憶

> このMarkdown **1ファイルが短期メモの本体**。固定Inbox Issueの本文は未処理索引、`docs/SPEC.md` 等は正式仕様。話題別・チャット別にメモファイルを増やさない。

## 未処理メモ

### M-009
- 件名: GitHub Pagesでの戦闘PoC一般公開の検討
- 採否: tentative（公開の意向はあるが、実操作の承認は未取得）
- 同期状態: pending
- 内容: 現行戦闘PoCをGitHub Pagesで一般公開する案。ゲーム実装は[PR #6](https://github.com/elizabeeeth555/throne-of-succession/pull/6)、戦闘仕様の正本化は[PR #10](https://github.com/elizabeeeth555/throne-of-succession/pull/10)でmainに反映済み。ただし**リポジトリPublic化・Pages設定・GitHub Actions追加・デプロイは未承認かつ未実施**。公開前に全ブランチ・コミット履歴・Issue/PR・添付・秘密情報・公開したくない資料を確認し、ViteのPages配信パス、テスト、公開後動作確認の計画を整理する。公開作業と外部への公開は別途ユーザーの明示承認が必要。
- 根拠: 2026-11-18「大きな不具合も無さそうだからマージしよう。そのあとはリポジトリを公開にしてgit hub pagesで公開しようと思う」との意向。
- 次の一手: 公開前の安全・履歴監査と公開手順案を作成。M1の試遊とは独立タスクとして扱う。
- 反映: 公開案は未実施・未承認のため引き続き短期メモに保留。過去のマージ・設計決定はmainとGit履歴を参照し、MEMOに重複保存しない。

<!-- 導入先の実メモはM-001から追記。以下は例なのでIDを予約しない。
### M-XXX
- 件名: 短い件名
- 状態: confirmed / pending
- 内容: 決定要点・条件
- 根拠: 日付＋承認の要旨
- 変更: 元IDと変更範囲（必要時）
- 反映: 正本パス＋ブランチ／SHA（必要時）
-->

## 更新のルール

- 採否 `confirmed / tentative / needs-decision / rejected` と同期状態 `pending / branch-ready / reflected / withdrawn` は別軸。曖昧な同意を勝手にconfirmedにしない。
- 重要な決定・保留・変更・撤回を節目で記録。一言ごとに更新しない。旧ID・条件・根拠を照合し重複を防ぐ。
- **メモMarkdownの保存・再取得→Issue索引更新・再取得**の順。単一ライター・直列更新。索引更新失敗時はメモから再構築。競合・未知IDなら停止。
- main正本（または事前承認された継続管理先）へ反映済みと確認したIDの節だけ削除し、索引から外す。Git履歴を維持。未マージでは消し込まない。
- 旧Issueコメントは移行前の履歴として残す。秘密情報は最初から保存しない。
