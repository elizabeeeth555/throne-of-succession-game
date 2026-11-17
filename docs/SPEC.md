# SPEC — 継戦の王座の正式仕様入口

> **導入開始時点のmainは初期READMEのみ**で、PoCの既存資料は別ブランチにある。このファイルの設置は、未マージの草案を正式承認・main反映したことを意味しない。

## 目的と検証の核

- 作品の核：前回の自分が次回の敵になる世代継承型ローグライクカードゲーム。
- 現在の最優先：色付きマナ抽選・公開マナ袋・持ち越しプールの選択が面白いかを確かめる **バトルPoC**。
- 次段階の候補：継承PoC、ローグライクのラン、作品化。PoC段階では無断実装しない。

## 既存PoC資料（未マージ）

確認した `docs/initial-project-overview` ブランチ（HEAD `8e5b6786d39dc6459e8b225cdfa558696aa153fc`）：

- [概要README](https://github.com/elizabeeeth555/throne-of-succession/blob/docs/initial-project-overview/README.md)
- [PoC 01 戦闘仕様（草案）](https://github.com/elizabeeeth555/throne-of-succession/blob/docs/initial-project-overview/docs/poc-01-battle-spec.md)
- [PoC 01 戦闘UI（草案）](https://github.com/elizabeeeth555/throne-of-succession/blob/docs/initial-project-overview/docs/poc-01-ui.md)
- [PoC 01 実装用暫定仕様案（レビュー待ち）](https://github.com/elizabeeeth555/throne-of-succession/blob/docs/initial-project-overview/docs/poc-01-implementation-draft.md)

資料には既存の合意事項と、未承認の暫定数値・処理順序などが混在する。**個別の採用状態は各資料の記述・ユーザーの明示承認で照合**する。たとえば実装暫定案全体は2026-11-17時点でレビュー待ちと記載されている。

## 正本化の方針

- PoC仕様のレビュー・承認後、必要な仕様をこのSPECまたは `docs/features/` の単一正本へ移管し、旧資料の重複定義・参照先を整理する。
- 未承認の草案を確定扱いしない。仕様採用、作業ブランチ実装、main反映、公開、実機検証はそれぞれ別状態。
- 今の作業状況は [status](status.md)、メモは [MEMO](MEMO.md)、操作権限は [PROJECT](PROJECT.md) に保存し、ここに重複させない。
