@AGENTS.md

クラウド環境ではGitHubを`gh api`（REST）で操作する（`gh pr`・`gh issue`はGraphQLのため失敗する）。

## UI・Godot実装の重要規約（要約。正本は[docs/UI_CONVENTIONS.md](docs/UI_CONVENTIONS.md)、作法は`.claude/skills/throne-godot-ui/`）

`game/`のUI・シーン（`.tscn`／`.tres`）・GDScriptを実装・レビューするときは、上記スキルも読む。

- UIは**全画面シーン方式**。見た目は`.tscn`／`.tres`（Theme・共有Resource）、GDScriptは状態反映・入力・動的生成だけ。画面単位で完全移行し、1画面にコード生成UIとシーンUIを混在させない。
- コードでControlを大量生成しない／配置値・色・サイズをコードで上書きしない／画面全体の全消去・再構築をしない。繰り返し要素は部品シーンを`Instantiate()`して差分更新する。
- Godot 4のGDScriptのみ（C#・.NETは使わない）。Godot 3系API・文字列接続の`connect`・`yield`は使わない。
- `core`・`content`にGodot依存を持ち込まない。ルール判断は`core`、`game`は表示と入力。保存形式を変えたら`RunSave.Version`を上げる。
- ユーザーがGodotエディタで視覚調整する`.tscn`／`.tres`をAIが変更するときは、作業範囲（対象ファイルと変更の種類）を依頼に明示する。既存の見た目の値を書き換えない。同一シーンを同時に編集しない。
- Godotが無い環境では見た目を確認できない。目視未確認はPRに明記する。
