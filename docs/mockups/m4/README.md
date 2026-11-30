# M4 PCモック — 承認済み最新版

M4第1段階の画面配置・状態例。2026-11-30ユーザー確認・了承。設計根拠は[設計MEMO](https://github.com/elizabeeeth555/throne-of-succession/blob/eec4bc57a1ef4f4f105e5d4bd08ff8d72ec2acaa/docs/MEMO.md)。実装時の仕様正本は[SPEC](../../SPEC.md)であり、モック内の仮データ・装飾・寸法から新しい仕様を導出しない。

## 運用

- このディレクトリには承認済みの最新版のみを格納する。ファイル名は画面ごとに固定し、承認後の変更は同じパスへ差し替える。旧版はGit履歴で追跡する。
- 未承認案・比較案・重複原本を格納しない。旧確認用資料・MEMOブランチ上の旧モックは実装の参照元にしない。本ディレクトリのmain上の固定パスを最新版の参照先とする。
- Codexへの実装依頼では、Issueに固定された正式SPECとモックの完全なコミットSHAを指定する。食い違いは実装前に確認する。

| 画面・資料 | MEMO根拠 |
|---|---|
| [戦闘](battle.html) | AR・AS・CL・DU〜DY（F案ベースの統合v1） |
| [マップ](map.html) | CM・CN・DQ・DR・DT |
| [編成](formation.html) | CO〜CQ |
| [カード獲得](card-reward.html) | CR〜CU・CX・CY |
| [マナ工房](mana-workshop.html) | CV〜CZ |
| [刻印工房](inscription-workshop.html) | H・CX・CY・DA |
| [行商人](merchant.html) | DB・DC |
| [治癒の泉](fountain.html) | DE・DF |
| [王門の支度場](king-gate.html) | DG・DH |
| [英雄選択](hero-selection.html) | DN・DO |
| [ラン終了](run-result.html) | DP・DZ（HTMLは基本配置のみ。リタイア状態等はSPECに従う） |
| [分岐設計図](map-route.html) | BD・BE・DR（初回試遊の経路設計図。実画面ではない） |

PCマップUI v4は2026-11-30にユーザー了承。分岐設計図とは別の実画面配置例。

承認の対象は上記HTMLの配置・状態例。カード獲得・マナ工房・刻印工房は同名の過去原本が複数あり、以前の承認時のバイト同一性は未確認だが、今回の確認対象を最新版とする。戦闘統合v1はChromium 1366×768の静的描画確認済み。他の修正版のブラウザ再描画・実操作・実機検証は未実施。ゲーム仕様や未決事項の追加承認を意味しない。

戦闘統合v1は20状態の静的例。保存候補の自動選択は解除可能（0個可）。特殊カードの追加選択は情報過多時に限り小型サブモーダルも可（DY節）。サブモーダルは許容方針で、今回のHTMLに新規状態を追加したものではない。
