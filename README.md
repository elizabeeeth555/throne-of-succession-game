# 継戦の王座（Throne of Succession）— Godot開発版

> 王を討て。そして、王となれ。

**ジャンル：** ソロプレイ向け世代継承型ローグライクカードゲーム。  
**このrepoの位置づけ：** ゲームエンジン版（Godotを2026-12-01に正式採用。言語は2026-12-12にGDScriptへ全面移行を決定し、移行を完了した）の開発用repo。

「前回の自分が、次回の敵になる」を核に、公開マナ袋・色付きマナの抽選・温存と、道中のデッキ構築による選択の面白さを作る。

## 旧Web版との関係

React／Vite／TypeScriptで作ったWeb版の戦闘PoC・M2試遊・プレイ計測は、旧Web版repo [elizabeeeth555/throne-of-succession](https://github.com/elizabeeeth555/throne-of-succession) にある。このrepoはそこから資料を引き継いで分離したもので、Web版のコード・ビルド設定・外部サービス設定は持たない。旧Web版のコードをそのまま移植することは前提にしない。

## 現在の状態

- 構成は`game/`（Godotプロジェクト。言語はGDScriptのみ）。`game/core/`（Godotに依存しないルール）・`game/content/`（`core`の型で定義するゲームの中身。カード・敵・英雄の初期構成など）・`game/test/`（GUTのテスト）・画面（`game/Screens/`ほか）。依存は画面→`content`→`core`の一方向で、`core`は`content`を参照しない。置き場所と命名は[GDSCRIPT_CONVENTIONS](docs/GDSCRIPT_CONVENTIONS.md)。
- `game`の起動シーン（`game/Main.tscn`）から、タイトル→英雄選択→マップ（13マス＋王戦）→戦闘→リザルトまで、単独1ランが通る。ランは自動保存され、タイトルの「続きから」で中断した地点から再開できる。報酬・編成・施設・刻印のルールなどはまだなく、マップの戦闘以外のマスは通過するだけ。素材の差し替え方は`game/assets/README.md`。
- 使う版はGodot 4.7.2（標準版。.NET版・.NET SDKは使わない）。版と一括検証コマンドの正本は[PROJECT](docs/PROJECT.md)。
- 仕様の数値・例外・未採用の将来案はREADMEに再定義しない。[SPEC](docs/SPEC.md)の実装状態は、M4項目はこのrepoに対するもの、M1・M2項目は旧Web版に対するもの。

## Windowsでの開き方

1. [Godotのダウンロードアーカイブ](https://godotengine.org/download/archive/)から**4.7.2-stable**の**標準版**（Windows x86_64）を取得してzipを展開する。.NET版は不要。
2. このrepoをクローンし、Godotを起動して、プロジェクトマネージャーの「インポート」で`game/project.godot`を選ぶ。
3. 開いたらF5（または右上の再生ボタン）で実行する。画面の中央に「継戦の王座」と表示されれば動作している。

GDScriptの編集は、Godotの内蔵スクリプトエディタでよい（インデントはタブ）。インデント・改行コードは`.editorconfig`（GDScriptはタブ）と`.gitattributes`（LF）で揃えている。

テストは、Godotのヘッドレス実行で行う（エディタは開かない）：`GODOT=<Godot実行ファイル> tools/test_gut.sh`（GUT）と`GODOT=<Godot実行ファイル> tools/verify_load.sh`（インポートと、全シーンの読み込み・全スクリプトのコンパイル）。Godotの版の取得は`tools/install_godot.sh`。

## 開発資料

- [AGENTS — AI向け入口](AGENTS.md) ／ [資料索引](docs/README.md)
- [SPEC — 適用スコープ・実装状態付きの確定仕様](docs/SPEC.md)
- [MEMO — 検討中の案と次に決めること](docs/MEMO.md)
- [ROADMAP — プロジェクト全体のM0〜M6](docs/ROADMAP.md)
- [PROJECT — 技術構成・権限・検証コマンド](docs/PROJECT.md)
- [WORKFLOW — 共通のIssue駆動開発工程](docs/WORKFLOW.md) ／ [CODING_STANDARDS](docs/CODING_STANDARDS.md)
- [承認済みM4 PCモック](docs/mockups/m4/README.md)
- [GitHub Issues — 実行タスク](https://github.com/elizabeeeth555/throne-of-succession-game/issues) ／ [Pull Requests — 差分・検証・マージ](https://github.com/elizabeeeth555/throne-of-succession-game/pulls)

現在の次の作業はROADMAPとopen Issue／PRを取得して判断する。
