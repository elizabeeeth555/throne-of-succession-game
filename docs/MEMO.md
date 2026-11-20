# MEMO — 未確定事項と次の壁打ち

> **未決事項だけを保持する。** 確定仕様は[SPEC](SPEC.md)、全体計画は[ROADMAP](ROADMAP.md)、作業は[Issue](https://github.com/elizabeeeth555/throne-of-succession/issues)、実装・マージ状態はPR・Gitを見る。書式は[WORKFLOW](WORKFLOW.md)の最小フォーマットに従う。
>
> [移行前の詳細な議論履歴](https://github.com/elizabeeeth555/throne-of-succession/blob/chore/decision-memo/docs/MEMO.md)は旧ブランチに保管（移行時のblob SHA: `8371cebc47e2234a6848dd9cff46a35e648ba4e7`）。旧ブランチは移行の確認が終わるまで削除・一括マージしない。

### M-002 ボスの行動意図予告
- 案：公開済みのマナ1個の予告とは別に、攻撃・防御などの行動意図を大まかに予告する。
- 未決：種類・決定タイミング・ボスAIの制約・UI。M1での実装は未承認。
- 次：M1試遊[Issue #18](https://github.com/elizabeeeth555/throne-of-succession/issues/18)の感想を見て必要性を判断。

### M-009 GitHub Pages一般公開
- 案：現在のPoCをPages等で一般公開する。
- 未決：履歴・秘密情報の監査、Private→Public変更、既存Vercelとの役割。新たな公開・権限変更は未承認。
- 次：公開を進めるか決めたら、監査と公開操作を別Issue化して個別承認を取る。

### M-012 友人向けプレイログ自動収集
- 案：少人数・軽量なSupabase匿名Auth＋同意制の自動収集。合意済みの方向性は[計測仕様](features/play-telemetry.md)を参照。
- 未決：RLS直アクセス／Edge Function、同意UI、送信待ち・再送・撤回・削除と90日保持の具体的な実装方法。
- 次：[Issue #20](https://github.com/elizabeeeth555/throne-of-succession/issues/20)で詳細設計を決める。実装・Supabase設定は別承認。

### M-014 マナプール干渉
- 案：自分のプールにある色と一致する敵プールマナ1個を破壊するカード。
- 未決：コスト、発動タイミング、空振り・対策・強さ。未採用。
- 次：M2の交換カードを設計するときに採否を再検討。

### M-015 破陣
- 案：次の攻撃＋4・バリア貫通。コストは青2／青1＋黄1の2候補。
- 未決：コスト、効果自体の採否、増幅との適用順。第三者レビューの推奨はユーザー承認ではない。
- 次：M2交換カードの検討時に再評価。現時点ではM2開始の前提にしない。

### M-018 M2黄デッキと交換候補
- 案：黄初期5枚の候補は斬撃・防御・調律・剥奪・分岐術。初期調律は色変換＋小強化、剥奪は相手プール干渉、分岐術は支払色による分岐（黄枝の追加抽選は最大4・重複なし）を検討。精密調律は全流派向けの道中コンボカード候補。
- 未決：黄の3カードの効果・条件・採否、全流派の数値、道中交換・マナ袋変更の細部。赤・青デッキの採用済み構成は[SPEC](SPEC.md)参照。
- 次：①[Issue #19](https://github.com/elizabeeeth555/throne-of-succession/issues/19)で黄の効果確定 → ②3流派のコスト・数値 → ③道中交換カードの設計。

### M-019 世界観・世代物語の仮案
- 案：旧版の世界観（災厄、王座による封印、灰鎖の老王、英雄の継承、第二紀の戦王、城の経年崩壊）を新版の物語に流用する。旧ゲームルール・素材は自動移植しない。
- 未決：新版での正式採用範囲、主人公・王の名称、災厄の理由、復讐動機、登場人物・意匠、ゲーム進行への影響。
- 次：M3世代継承PoCに着手する際に、[移行前SPECの世界観全文](https://github.com/elizabeeeth555/throne-of-succession/blob/e62440e34a83b04de2c4d2345c1babbc94e981ca/docs/SPEC.md)と[旧版](https://github.com/elizabeeeth555/roguelike-card-game/blob/main/docs/features/world-assets.md)を確認し、採用内容をSPECへ移す。

### M-020 M2構築の未決詳細
- 案：マナ袋は当面赤3・青3・黄3で試す。ボス戦前に袋の1個を色変更、道中でカード2〜3回交換する構成を検討。
- 未決：交換回数・候補の提示数、ボス前の色変更条件、精密調律のコスト・発動条件・追加使用上限、M2での実際の戦闘数値。
- 次：黄初期カードの効果・全流派の試遊数値が固まった後に具体化。

---

**更新方針**：案・未決・次の判断を短く保つ。確定した内容はSPEC／ROADMAPへ、実行作業はIssueへ移し、反映を確認後にメモを消し込む。決定・撤回の履歴はGitに保存。固定Inboxは使用しない。
