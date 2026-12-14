# PROJECT — 継戦の王座（新規作り直し）の固有設定

> このアプリ固有の値と例外の正本。**未設定＝未確認**であり、承認・実施済みとは扱わない。共通ルールは[WORKFLOW](WORKFLOW.md)、採用仕様は[SPEC](SPEC.md)に置く。

## 基本情報

- プロジェクト名：継戦の王座（Throne of Succession）
- 目的と対象ユーザー：前回の自分が次回の敵になる、世代継承型ローグライクカードゲームを新たに作り直す（ソロプレイ向け）。旧版`roguelike-card-game`とは別の新規プロジェクトであり、旧コードや仕様を無条件に移さない（[資料索引「王座固有の原則」](README.md#王座固有の原則)）。
- 最初に確認するMVP／PoC：マナ抽選・公開マナ袋・マナプールの判断が面白いかをバトルPoCで検証。継承・ラン全体・作品化は後工程（具体的な動作はSPEC、段階は[ROADMAP](ROADMAP.md)）。
- 対象GitHub（owner/repo）：`elizabeeeth555/throne-of-succession-game`（private）。Godot開発版。旧Web版は[`elizabeeeth555/throne-of-succession`](https://github.com/elizabeeeth555/throne-of-succession)（凍結扱い。本repoでは変更しない）
- 対応環境・技術・ローカル開発環境：ゲームエンジンは**Godotを正式採用**（2026-12-01。適性検証[#4](https://github.com/elizabeeeth555/throne-of-succession-game/issues/4)の[結果](https://github.com/elizabeeeth555/throne-of-succession-game/issues/4#issuecomment-7313443883)を受けて決定）。言語は**GDScriptに全面移行**した（決定2026-12-12・[Issue #68](https://github.com/elizabeeeth555/throne-of-succession-game/issues/68)、完了はG3の[Issue #71](https://github.com/elizabeeeth555/throne-of-succession-game/issues/71)）。版は**Godot 4.7.2（標準版。.NET版・.NET SDKは使わない）**（`tools/godot-version`で固定）。構成は`game/`（Godotプロジェクト）の中に、`game/core/`（Godotに依存しないルール）・`game/content/`（`core`の型で定義するゲームの中身。カードのカタログなど。Godotに依存しない。参照は`content`→`core`の一方向だけ）・画面（`game/Screens/`ほか。`core`と`content`を参照）・`game/test/`（GUTのテスト）。置き場所・命名・テストは[GDSCRIPT_CONVENTIONS](GDSCRIPT_CONVENTIONS.md)。開き方は[README](../README.md)。実装方針は下の「[Godot版の実装方針](#godot版の実装方針2026-11-18confirmed2026-12-01godot版向けに改訂2026-12-15gdscript版へ更新)」。
- 費用上限・外部サービス：費用上限は**未設定**（課金は下の「作業権限」のとおり別途明示承認）。外部サービスについては次の2点を分けて扱う。
  - 承認状態：本repoで承認済みの外部サービス連携・自動デプロイ例外はない（GitHubのIssues・PR・Actions以外）。旧Web版のVercel連携・Supabase（TEL-002の外部送信先）とその例外は旧repoに関するもので、本repoには適用しない。
  - 実際の接続：Vercel等が本repoに接続されているかは**未確認**。2026-12-01時点でPR #3のコミット（`ede94ba`）にVercelのコミットステータスはなかった（GitHub Actionsのチェックのみ）が、これは接続がないことの確認ではない。
- 一括検証コマンド（`check`相当）：次の3つを順に実行する（CIの品質チェック`check.yml`も同じ内容）。`python3 .claude/hooks/test_guard.py`（Claude Code用ガードのテスト）／`GODOT=<Godot> tools/test_gut.sh`（GUT。headless。失敗・0件実行・`SCRIPT ERROR`は非ゼロ終了）／`GODOT=<Godot> tools/verify_load.sh`（インポートの後、全`.tscn`の読み込みと全`.gd`のコンパイルを確かめ、`ERROR`・`SCRIPT ERROR`があれば失敗）。Godotは`tools/install_godot.sh`が`tools/godot-version`の版をSHA512検証つきで取得する。書き出しはCIに含めない（[CODING_STANDARDS 7.4](CODING_STANDARDS.md)）。検証層自体のテスト（壊したfixtureが失敗するか）と補助のスクリーンショットは別ワークフロー`godot.yml`で実行する。
- 公開／自動デプロイの影響・承認済み例外：リポジトリはPrivate。本repoには自動デプロイ・公開連動の承認済み例外はない（実際の接続の有無は上の「外部サービス」のとおり未確認）。公開・デプロイ設定の追加・手動デプロイは別承認。旧Web版repoの既存Vercel連携による自動デプロイ例外（2026-11-19ユーザー承認）は旧repoに関するもので、本repoの現行手順ではない。
- 導入状態：共通テンプレート（[`elizabeeeth555/ai-dev-template`](https://github.com/elizabeeeth555/ai-dev-template)）main `2863c91`の共通ファイルを反映（初回の導入は[Issue #57](https://github.com/elizabeeeth555/throne-of-succession/issues/57)、以降はテンプレート更新のPRで反映）。main反映の有無はmainの履歴・PRで確認する。共通規約の更新時は双方の差分を確認し、アプリ固有の例外はこのPROJECTに記す。

## 資料の設定

- 確定仕様：`docs/SPEC.md`。独立した機能は`docs/features/*.md`（現在はなし。旧Web版のプレイ計測仕様は[旧repoの該当ファイル](https://github.com/elizabeeeth555/throne-of-succession/blob/a4b90d5479b86fc6a0871885dc670e080c340f04/docs/features/play-telemetry.md)）。対象スコープと実装済み／未実装を区別し、機能別仕様と二重定義しない。
- 承認済み画面モック：[docs/mockups/m4/README.md](mockups/m4/README.md) を入口とする。承認済み最新版のみ同一パスへ差し替え、過去版はGit履歴へ。モックは画面配置・状態例の参照でありゲーム仕様はSPECを優先する。
- 未決・次に決めること：`docs/MEMO.md`
- **MEMOの基準参照ref：`main`**（進行中の作業メモは`memo/<work-item>`ブランチ。運用は[WORKFLOW付録「MEMOの運用」](workflow/memo.md#memoの運用)）
- 長期目標：`docs/ROADMAP.md`
- 実行作業：対象repoの[GitHub Issues](https://github.com/elizabeeeth555/throne-of-succession-game/issues)。実装差分・CI・マージ：PR・Actions・Git。
- 旧status・旧固定Inbox・旧MEMOブランチなど旧履歴の扱い：[資料索引「王座固有の原則」](README.md#王座固有の原則)。
- 資料では特定のAI製品名ではなく役割名（相談AI・実装AI・レビュー担当）を使う。ツールが読み込むファイル・設定（`CLAUDE.md`・`.claude/`など）とその説明は除く。

## 作業権限

共通の承認ルールは[WORKFLOW「権限」](WORKFLOW.md#権限)が正本。ここには**このアプリの値と例外だけ**を書く。未設定の例外は「なし」として扱う。

| 項目 | このアプリの値 |
|---|---|
| 作業ブランチのcommit・pushを常に許可する範囲 | **未設定**（作業依頼ごとに承認） |
| repo設定「Automatically delete head branches」 | **無効**（2026-12-01 GitHub APIで本repoの`delete_branch_on_merge: false`を確認。以前の「有効」の記録は旧repoのもの） |
| main直接編集の例外許可 | **未設定**（例外なし） |
| 既存自動デプロイ・公開連動 | **なし**（本repoに承認済みの自動デプロイ例外はない。旧Web版repoのVercel自動デプロイ例外は本repoに適用しない） |
| 別途明示承認が必要なもの | 新規公開・手動デプロイ・デプロイ設定の追加／変更・課金。GitHubのPrivate→Public化、GitHub Pagesの新規公開、外部配信先の追加・連携設定、環境変数／秘密情報の変更、課金や破壊的操作 |

- ローカル未コミット／未追跡成果・既存ブランチ・PR・旧履歴を保護する。ローカルPCの未コミット・未追跡ファイルはGitHub接続では見られないため、実装AIが作業する際に別途保護・確認する。参照や権限を確認できない重要操作は停止。

## Godot版の実装方針（2026-11-18・confirmed、2026-12-01・Godot版向けに改訂、2026-12-15・GDScript版へ更新）

- **基本方針：初期PoCから責務を明確に分け、ルールを画面・エンジンから切り離して部品として検証・交換できる構造で実装する。** これは今後の実装AIへの依頼、設計レビュー、実装レビューで必ず考慮するプロジェクト固有の重要方針。
- 戦闘のルール・状態遷移・カード効果・マナ管理・ボスの判断は`game/core/`（Godotに依存しないGDScript）に置く。画面（`game/Screens/`ほか）は表示と入力だけを担い、`core`の公開された操作を呼び出す側として扱う。
- データ定義や保存・受け渡しの境界を明確にし、乱数や時刻などの外部依存は`core`の外から渡して制御できる形にする。主要ルールはシーンを開かずにGUT（`game/test/`）で自動テストできるようにする。
- ただし、将来用の未使用クラス・インターフェース・汎用基盤を先行構築しない。現時点で必要な責務に応じた最小限の分割を優先し、既存コードの大規模な作り直しは変更範囲を明示して別途承認する。
- 可読性・保守性・拡張性を常に担保する。大きめの実装の前には、構造を確かめる設計の段階をはさむ（2026-12-02追加）。
- ソースは常に本番で動く想定で書く。フォルダ・名前空間・型・メンバーの名前やコメントに、マイルストーン名（M2・M4など）や「検証用・試遊用・PoC」など開発段階に依存する表現を書かない。SPECの項目ID（例：M4-BAT-004）をコメントで参照するのはよい（2026-12-02追加）。
- プロジェクト全体の段階・完了判断は[ROADMAP](ROADMAP.md)。実装方針の採用と、個別機能の仕様確定・実装許可は別の判断とする。

## 相談の進め方

- ゲームデザインは戦略性・プレイヤーの意思決定・バランス・独創性・実装コストで客観的に評価し、ユーザーの熱意や既存案に合わせて甘くしない。
- 良い点・問題点・根拠・未検証の点を分け、既存案の問題点や代替案も出す。

## 再開

- 再開の手順は[WORKFLOW「再開の手順」](WORKFLOW.md#再開の手順)。
- アプリ専用AIプロジェクトの指示文：相談AIのプロジェクト指示文は、ユーザーが新しいIssue駆動フローに合わせて更新したと報告（2026-11-20）。GitHub接続から設定画面の本文は直接確認できない（今回のテンプレート導入に合わせた更新は**未確認**）。**指示文には恒常的な役割・参照先・権限だけを置き、開発の進行状況・次の作業・Issue番号・一時的なrefは記載しない**。正式設定はユーザーが行う。
