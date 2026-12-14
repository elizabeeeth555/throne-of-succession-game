# 資料索引

> 各資料の役割と置き場所の正本はこの表。ほかの資料では役割を定義し直さない。

| 参照先 | 正本の役割 | 更新の目安 |
|---|---|---|
| [AGENTS](../AGENTS.md) | AI向けの読み始めと場面ごとに読むもの（共通の入口形式。値の再定義はしない） | 入口変更時 |
| [WORKFLOW](WORKFLOW.md) | **完全共通**の核：権限（承認の正本）・レビューとマージ・状態の意味・再開の手順。付録（`workflow/`）：記録の書式・MEMO運用・Issue駆動8工程・Git保護・配布物の区別 | 共通フロー改訂時 |
| [BOOTSTRAP](BOOTSTRAP.md) | **完全共通**の新規立ち上げ・既存repoへの導入の手順（その場面だけ読む） | 共通フロー改訂時 |
| [CODING_STANDARDS](CODING_STANDARDS.md) | **完全共通**のコード品質規約 | 共通規約改訂時 |
| [REVIEW_FORMAT](REVIEW_FORMAT.md) | **完全共通**のPRレビューコメントの書式 | レビュー運用の改訂時 |
| [PROJECT](PROJECT.md) | **アプリ固有**の目的・環境・作業権限の値・MEMO基準ref・検証コマンド／共通ルールからの例外（Godot版（GDScript）の実装方針、相談の進め方を含む） | 設定や権限が変わった時 |
| [SPEC](SPEC.md) | **アプリ固有**の採用済みゲーム仕様・対象スコープ・実装状態 | 仕様変更／実装完了時 |
| `docs/features/*.md` | 独立した機能の仕様（必要時だけ追加） | 機能仕様の変更時 |
| [プレイ計測仕様（旧Web版repo）](https://github.com/elizabeeeth555/throne-of-succession/blob/a4b90d5479b86fc6a0871885dc670e080c340f04/docs/features/play-telemetry.md) | 旧Web版の計測イベント・保存・同意の正本（TEL-001／002）。本repoには置かない | 旧repoで管理（本repoでは更新しない） |
| [UI_CONVENTIONS](UI_CONVENTIONS.md) | **アプリ固有**のUI規約：全画面シーン方式・画面／部品シーン・Theme・Resourceの置き場所と命名・視覚調整ファイルの担当分離（作法の要点と判定は[スキル](../.claude/skills/throne-godot-ui/SKILL.md)） | UI方式・規約の変更時 |
| [GDSCRIPT_CONVENTIONS](GDSCRIPT_CONVENTIONS.md) | **アプリ固有**のGDScript移行（2026-12-12決定）の規約：`game/`内のフォルダ構成（core／content／game相当）・`class_name`と命名・テスト（GUT）の置き場所と実行 | GDScript規約の変更時 |
| [UI_CURRENT_SCREENS](UI_CURRENT_SCREENS.md) | 現行画面の構成・主要操作の記録と画面ごとの移行状況（移行前後の比較用）。スクリーンショットは`screenshots/` | 画面を移行した時 |
| [承認済みM4 PCモック](mockups/m4/README.md) | 画面配置・状態例。数値・動作の正本はSPEC | 画面案の承認・変更時 |
| [MEMO](MEMO.md) | **アプリ固有**の直前の議論・未決事項・暫定決定・次に判断すること（議事録・実装進捗ではない） | 重要な議論の節目 |
| [ROADMAP](ROADMAP.md) | **アプリ固有**の全体目標・段階（M0〜M6）・完了判断 | 全体方針変更時 |
| [GitHub Issue](https://github.com/elizabeeeth555/throne-of-succession-game/issues)（[テンプレート](../.github/ISSUE_TEMPLATE/work-item.md)） | **1作業1Issue**：目的・作業範囲・担当・完了条件・依存・対象外・結果 | 必要な作業が発生した時 |
| [GitHub PR](https://github.com/elizabeeeth555/throne-of-succession-game/pulls)・CI・commit（[PRテンプレート](../.github/PULL_REQUEST_TEMPLATE.md)） | 実際の差分・レビュー・テスト・main反映の証拠 | PR時 |
| [共通Skills](../.agents/skills/) | 定型作業の補助（Issue起案・実装・レビュー・整合確認） | 共通フロー改訂時 |
| [CLAUDE.md](../CLAUDE.md)・`.claude/` | Claude Code用の入口とガード（hook）。`.claude/skills/throne-godot-ui/`はこのプロジェクト専用のGodot UI・実装スキル（実装・レビュー共通） | 共通設定の改訂時／UI規約の変更時 |

**再開時：** 手順は[WORKFLOW「再開の手順」](WORKFLOW.md#再開の手順)。

**単一正本：** 仕様・数値の置き場所、Issueに仕様本文を複写しないことなどはWORKFLOW付録の[spec-issue](workflow/spec-issue.md)が正本。

アプリ個別の初期化時にこの索引のリンク・実際の資料有無を点検する。存在しないfeaturesファイルは作らなくてよい。

## 王座固有の原則

- **旧版を無条件に引き継がない**：旧版`roguelike-card-game`のルール・コード・素材は無条件に移植しない。新しいPoCの仮バランスを恒久仕様とは扱わない。
- **採否を混ぜない**：採否の異なる案を混ぜない。過去のconfirmedを後のtentativeで勝手に置換しない。
- **旧履歴の扱い**：`docs/status.md`と固定Inbox索引は使わない（WORKFLOW付録の[maintenance](workflow/maintenance.md)）。旧status・旧固定Inbox [Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2)・[`chore/decision-memo`の旧MEMO](https://github.com/elizabeeeth555/throne-of-succession/blob/21f4eb88090e7a91be7dee011079f2420235f572/docs/MEMO.md)は固定SHAで参照する過去の履歴として保護し、運用正本と混同しない。旧内容を現行仕様へ取り込まない。完了済みの旧ブランチは、必要な内容の引き継ぎとmainへのコミット履歴の包含を確認した上で、別承認により削除できる。過去の運用変更の経緯は[Issue #21](https://github.com/elizabeeeth555/throne-of-succession/issues/21)・[PR #23](https://github.com/elizabeeeth555/throne-of-succession/pull/23)。
