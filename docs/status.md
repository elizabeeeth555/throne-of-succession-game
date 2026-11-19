# 現在の開発状態

> 2026-11-19時点の確認済みスナップショット。仕様は [SPEC](SPEC.md) と機能別正本、固有設定・権限は [PROJECT](PROJECT.md)、工程の検討案は [ROADMAP](ROADMAP.md)、未反映の判断は [固定Inbox Issue #2](https://github.com/elizabeeeth555/throne-of-succession/issues/2) と `chore/decision-memo/docs/MEMO.md` を参照する。過去のブランチ上の状況を現在のmainと混同しない。

## 目的と現在地

- **M0（戦闘PoC基盤）**：実装済み。React／Vite／TypeScript。戦闘ルールとReact UIを分離。
- **M1（マナ戦闘の面白さの検証）**：継続中。固定5枚での詳細な数値調整を延々と続けず、敵AIの判断品質を優先する。
- **M2（デッキ×マナ袋の構築PoC）**：未着手。**次に設計する工程**。カード選択とマナ袋の色構成の2軸を試し、構築ごとの戦略差を検証する。
- **M3（世代継承PoC）以降**：未着手。M1の実装・試遊とM2の設計完了を混同しない。

## main反映済みの主要成果（2026-11-19確認）

- **開発運用・品質基盤**：共通開発フロー、コーディング規約、GitHub Actions CI。運用の正本は [PROJECT](PROJECT.md)・[WORKFLOW](WORKFLOW.md)・[CODING_STANDARDS](CODING_STANDARDS.md)。
- **戦闘基盤・責務分離**：初期戦闘PoC [PR #6](https://github.com/elizabeeeth555/throne-of-succession/pull/6)、リファクタリング [PR #11](https://github.com/elizabeeeth555/throne-of-succession/pull/11) をマージ済み。
- **カード調整 STEP 1**：斬撃4→6。[PR #13](https://github.com/elizabeeeth555/throne-of-succession/pull/13) でmain反映済み。
- **カード調整 STEP 2**：増幅を倍率2倍から、次カードの正のダメージ・バリアへ固定＋6に変更。反撃上限は強化しない。[PR #15](https://github.com/elizabeeeth555/throne-of-succession/pull/15) でmain反映済み（merge `37ebda1754184d16573f72bf385a168adc5c299a`）。これらの数値はPoC試遊用で恒久バランスではない。
- **プレイ計測第1段階**：戦闘計測の正本 [PR #12](https://github.com/elizabeeeth555/throne-of-succession/pull/12)、ローカル保存・JSON出力・基本分析の実装 [PR #14](https://github.com/elizabeeeth555/throne-of-succession/pull/14) をmainへマージ済み（PR #14 merge `509a7cb8eba0862893b0d757565cf502d6667fa4`）。[機能別仕様](features/play-telemetry.md)を参照。iPhone実機SafariでJSONのダウンロード成功はユーザー確認済み。ただし全操作の実機検証完了を意味しない。
- **汎用ボスAI（M-017）**： [PR #16](https://github.com/elizabeeeth555/throne-of-succession/pull/16) をmainへマージ済み（merge `f174fbda02c6fc426f8eb2a4931fc6d02ede62aa`）。合法なマナ支払い集合、カードindex＋消費マナIDを保持した行動生成、共通戦闘エンジンでの検証・実行、勝利／通常評価の共通探索、同値状態の統合と探索上限を導入。カード名を条件分岐にした固定コンボ選択は追加していない。
- **CI（M-017）**：[作業ブランチrun 44466236667](https://github.com/elizabeeeth555/throne-of-succession/actions/runs/44466236667) と [PR #16側run 44470739790](https://github.com/elizabeeeth555/throne-of-succession/actions/runs/44470739790) の`check`成功を相談AIが確認。実装担当報告では全72テスト成功。Node環境の1,023ケースで最大120遷移・93状態・打ち切り0、95%点約2.3ms／最大約12.3ms。実機性能の保証ではない。

## 未確定・別作業

- **M1試遊**：AI改善後の少数の実戦試遊とログ比較は未実施。改善前の1戦の結果だけでは戦闘バランス・AI品質を確定できない。
- **カード STEP 3「破陣」**：迎撃の置換案は**保留・未採用・未実装**。青2と青1＋黄1の比較では後者が第一候補だが、M2の前提条件にしない。
- **AI探索の限界**：現在ターンの合法カード行動を探索。上限は暫定2,048遷移・深さ12。打ち切り時の最適性、将来カード増加時の性能、iPhone Safari実機の速度は未保証。マナ変換は現在OFFで、ON時のAI行動探索は未対応。
- **友人向け自動データ収集（計測第2段階）**：別チャット・別ブランチで設計／実装を進める。正式な導入・外部送信・サーバー保存・同意・削除設計の進捗は最新のM-012および関連する独立成果で確認し、戦闘AIのPRに混ぜない。
- **公開・デプロイ**：リポジトリはPrivate。既存Vercel連携の自動デプロイは承認範囲内であり、PR #16マージコミットのVercel成功ステータスを確認。一般公開・新たな外部送信を行ったことにはならない。
- **Git保護**：旧作業ブランチは削除していない。ローカルの未コミット・未追跡差分はGitHub接続から確認できないため保護対象として扱う。

## 次の一手

1. **AI改善版の戦闘を少数回試遊**：赤青黄で黄青払い増幅→赤斬撃が実行されるか、攻防・マナ保存の判断と体感速度を確認する。
2. **M2の構築ルールを壁打ち**：カード候補・デッキの選択制約・マナ袋の変更可能範囲・比較用の最小構築数を決める（具体数値・採用は未決定）。
3. **構築PoCを独立ブランチで実装・試遊**：構築ごとの判断・ボスAIの拡張性を比較し、必要になったカード調整だけ行う。
4. **計測第2段階は別チャットで並走**。PR作成・マージ・公開設定の変更は操作ごとに承認境界を守る。

M1を完了済みとは扱わず、試遊の継続とM2準備を並行する。
