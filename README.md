# 継戦の王座（Throne of Succession）

> 王を討て。そして、王となれ。

**ジャンル：** ソロプレイ向け世代継承型ローグライクカードゲーム。  
**現在の中心：** マナ戦闘PoCの試遊・検証。

「前回の自分が、次回の敵になる」を核に、公開マナ袋・色付きマナの抽選・温存と、道中のデッキ構築による選択の面白さを検証する。旧版の戦闘ルール・コード・素材を無条件に移植しない。

## 開始方法

Node.js 22.12以降とnpmを使用。現在のローカル戦闘PoCには、バックエンド・APIキー・環境変数は不要。

```sh
npm ci
npm run dev
```

通常はPCのlocalhostで開く。同じLAN上のスマホで試遊するときだけ `npm run dev -- --host 0.0.0.0` を使い、PCのLAN内IPへアクセスする。ルーターのポート転送・不特定多数への公開はしない。Windowsのファイアウォール設定にも注意。

### 操作の入口

カードを選んで使用し、「ターン終了」から次ターンに持ち越すマナを選ぶ。ボスのマナ予告・袋残数・マナプールを見ながら戦う。戦闘終了後は再戦できる。**カード効果・コスト・保存期限・表示ルールなどの正式な定義は[SPEC](docs/SPEC.md)のみ**を参照。M1試遊で採用した数値はM2や製品版へ自動適用しない。

### 開発者向けプレイ計測

開発ビルドでは画面の「計測（開発者用）」から、保存済みの戦闘ログをまとめてJSON出力・確認付き削除できる。通常ビルドでは開発者用操作を表示せず、端末内保存とJSON出力機能そのものは維持する。端末内保存は同意の有無にかかわらず継続する。TEL-002の外部送信は、データ収集設定で明示同意し、サーバーで確認できた後に開始した戦闘のみ対象。未設定・非同意時は送信しない。[Supabase設定・検証手順](supabase/README.md)を参照。保存失敗時は画面通知を確認し、必要ならタブを閉じる前に出力を試す。詳細な保存形式・分析の仕様は[計測機能別正本](docs/features/play-telemetry.md)を参照。

### Vercelのプレビュー確認

開発ブランチの試遊は、そのブランチに紐づく **Preview** デプロイを開く。Production（main）とは別の画面になる。Vercelの **Ready** はビルド成功を示すだけなので、デプロイ詳細のSourceで対象コミットとブランチを確認してから、トップ画面・設定メニュー・戦闘画面の動作を確認する。Ignored Build Stepでブランチが除外されている場合、コミットを追加してもプレビューは更新されない。

## 開発コマンド

```sh
npm run lint
npm run typecheck
npm test
npm run build
npm run check
```

`npm run check`は一括品質チェック。CIと実機試遊の結果は[GitHub Actions](https://github.com/elizabeeeth555/throne-of-succession/actions)・[Issue](https://github.com/elizabeeeth555/throne-of-succession/issues)・PRで確認する。READMEにテスト成功件数やPR待ちの履歴を積み上げない。

## コードの入口

| 場所 | 責務 |
|---|---|
| `src/battle/` | マナ・カード・戦闘状態遷移・ボスAI（Reactから独立） |
| `src/app/` | 画面の進行と入力・戦闘操作の橋渡し |
| `src/ui/`・`src/styles/` | 画面部品とPC／スマホ表示 |
| `src/telemetry/` | 戦闘ログ生成・保存・集計・出力 |
| `docs/` | 採用仕様・未決事項・全体計画・共通運用 |

現行のルール実装は`src/battle/rules.ts`、戦闘処理は`src/battle/engine.ts`。コードの実際の挙動と採用された仕様が一致するかは、対象のcommit／PRで検証する。将来Unityへ移行する場合に備えた責務分離は[PROJECT](docs/PROJECT.md)に置く。

## 開発資料

- [AGENTS — AI向け入口](AGENTS.md) ／ [資料索引](docs/README.md)
- [SPEC — 適用スコープ・実装状態付きの確定仕様](docs/SPEC.md) ／ [計測機能別SPEC](docs/features/play-telemetry.md)
- [MEMO — 検討中の案と次に決めること](docs/MEMO.md)
- [ROADMAP — プロジェクト全体のM0〜M6](docs/ROADMAP.md)
- [PROJECT — 技術・権限・Vercel自動公開の例外](docs/PROJECT.md)
- [WORKFLOW — 共通のIssue駆動開発工程](docs/WORKFLOW.md) ／ [CODING_STANDARDS](docs/CODING_STANDARDS.md)
- [GitHub Issues — 実行タスク](https://github.com/elizabeeeth555/throne-of-succession/issues) ／ [Pull Requests — 差分・検証・マージ](https://github.com/elizabeeeth555/throne-of-succession/pulls)

**仕様の数値・例外・未採用の将来案はREADMEに再定義しない。** これまでの詳細な実装メモ・性能計測・旧構想はGit履歴で確認できる。現在の次の作業はROADMAPとopen Issue／PRを取得して判断する。

## M2固定3流派・3戦試遊

トップのプレイ開始から未使用の「力・護・技」を選び、詳細画面でカード5枚と均等／流派特化袋の2択を確認する。確定で初めて戦闘を開始し、戻る操作では戦闘・抽選を開始しない。初戦は英雄アヴァン対M1王バドラー。
1・2勝で英雄のデッキ・名前・選択した初期袋構成を次の王へ継承し、まだ使っていない流派の次英雄を選ぶ。
3流派を1回ずつ使い、3勝でクリア、敗北・引き分けで終了。ランは保存せず、再読み込みで最初に戻る。
カード詳細の「使用する」後に支払い・効果対象を選択し、確定で使用。キャンセルでは消費しない。
数値と仮名は固定試遊用で、一般公開用の名称・権利承認ではない。詳細はSPECのM2-006〜011を参照。
