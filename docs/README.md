# 設計・運用資料の入口

> **このファイルは「どこが正本か」の地図。** 決定内容・技術数値・進捗をここに再定義しない。運用状態や権限は [PROJECT](PROJECT.md) を参照する。

| 資料 | 唯一の役割 | 更新タイミング |
|---|---|---|
| [PROJECT](PROJECT.md) | このプロジェクト固有の目的・repo・権限・メモの場所・公開連動・導入状態 | 初期導入、設定や承認境界の変更時 |
| [WORKFLOW](WORKFLOW.md) | AIと人の仕事の流れ、記録・同期・Git保護 | 運用ルールが変わった時 |
| [CODING_STANDARDS](CODING_STANDARDS.md) | AI・人間共通のコード品質、設計、検証、レビュー基準 | 品質規約を改善する時 |
| [MEMO](MEMO.md) | **未反映の判断・変更・保留の短期記憶**。固定Issue本文が索引 | 重要な議論の節目 |
| [SPEC](SPEC.md) | **正式仕様の初期正本**。機能別正本へ移管したらリンクのみ | ユーザーが内容を採用し、書込が許可された時 |
| [status](status.md) | **今の進捗・実装の状態・未解決・次の一手** | 重要な作業の完了・中断・再開時 |
| [ROADMAP](ROADMAP.md) | **将来の段階計画（草案）**。採否は草案内に記載し、現在地や正式仕様とは分ける | マイルストーン案・完了判断の見直し時 |
| [../AGENTS](../AGENTS.md) | AIの短い参照入口（重複記録禁止） | 参照先が変わった時 |

## 正本の分け方（ローグライク式を汎用化）

- **最初はSPEC.mdひとつで十分**。大きくなった機能だけ `docs/features/<機能>.md` に移して正本を一つにする。SPECの移管済み節はリンクに置換し、同じ仕様・数値を二重管理しない。
- 機能ごとに「責務、採用済みの振る舞い、主要条件、例外・非対象、受入条件、採用根拠、実装状態へのリンク」を必要な分だけ記す。仕様採用／実装／main反映／公開／実機検証は別の事実。
- `docs/history/` は残す価値のある旧設計・判断根拠があるときだけ作る。会話ログを無条件に複製しない。旧パスを使う資料があるなら移管先リンクを残し、履歴はGitで保護。
- `docs/production/`、`docs/assets/` は画像・音・動画・素材が必要な案件だけ。素材候補と採用原本、ライセンス、実装済みを別状態にし、公開範囲を確認する。
- `docs/architecture.md` は複数モジュールになり理解に必要な場合だけ追加する。単一の小さなアプリで資料を増やさない。
- 実装の試験ログ・大量スクリーンショットは原則gitに蓄積せず、必要な代表例・要約・再現方法をWork Item／PRに記録する。再利用や契約上必要な原本のみ例外として保存。

## 判断・参照の優先順位

1. 対象が明確な**最新のユーザー承認**（ただしGitHubの書込権限とは別）
2. **mainにある現在の仕様正本**（SPECまたは機能別正本）
3. **未マージの承認済み変更**（ブランチ・PRと状態を明記）
4. **単一MEMOの未処理メモ・固定Issue索引**（採用・反映状態を照合）
5. 旧設計・研究・制作候補・チャット記憶（履歴・参考であり現行仕様ではない）

最新承認が正本に未反映なら、正本を黙って上書きせず**差分と反映状態**を報告する。コードは実際の挙動の証拠であり、仕様採用の証明ではない。

## 状態軸と更新先

- **判断の採否**：`confirmed / tentative / needs-decision / rejected`（短期メモ）。
- **正本への同期**：`pending / branch-ready / reflected / withdrawn`（短期メモ）。
- **実装と検証**：未着手／実装中／ブランチ実装／main反映／公開／実機確認を区別（status、Work Item、PR等）。`confirmed` は `implemented` ではない。
- **保留案**：短期的に確認が必要ならMEMO。長期的に保留する採用前の案はstatusに短い参照、必要なら将来 `docs/backlog.md` を追加。単なる長文履歴の置場にしない。

**読み始め**：AGENTS → 本索引 → PROJECT・status → 固定Issue索引と必要なMEMO → 対象の正式仕様 → 関連コード・PR・Work Item。全ファイル一括読込は原則不要。

## このゲームの導入時点の注意

- 対象は『継戦の王座』の新規作り直し用repo。旧版 `roguelike-card-game` と別プロジェクトであり、旧版から仕様や実装を一括移植しない。
- `main` は導入開始時点で初期READMEのみ（SHA: `38657cca14f9eab774680400c893c07e5c56ad9b`）。PoCの設計資料は [未マージの `docs/initial-project-overview` ブランチ](https://github.com/elizabeeeth555/throne-of-succession/tree/docs/initial-project-overview) にある（確認時HEAD: `8e5b6786d39dc6459e8b225cdfa558696aa153fc`）。このブランチは無断マージ・削除・上書きしない。
- PoC資料の合意済み項目とレビュー待ちの暫定案を区別する。未マージの設計内容はmain正本として扱わず、採用後に `docs/SPEC.md` または機能別正本へ移すときに重複定義を解消する。
- 固定Inboxは [Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2)。継続メモ本体は [`chore/decision-memo` ブランチの `docs/MEMO.md`](https://github.com/elizabeeeth555/throne-of-succession/blob/chore/decision-memo/docs/MEMO.md)。書込担当・対象・更新順は [PROJECT](PROJECT.md) 第3・4節を参照。今後も運用資料の変更は専用ブランチで行い、PR作成・マージはそれぞれ承認を得る。
