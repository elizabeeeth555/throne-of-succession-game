# GDSCRIPT_CONVENTIONS — GDScript移行の置き場所・命名・テスト

> **アプリ固有**。GDScript全面移行の決定（2026-12-12、[Issue #68](https://github.com/elizabeeeth555/throne-of-succession-game/issues/68)）の基盤規約。仕様はSPEC、権限はWORKFLOW、コード品質はCODING_STANDARDS、UI方式は[UI_CONVENTIONS](UI_CONVENTIONS.md)が正本。層の責務と依存方向は[PROJECT](PROJECT.md#godot版の実装方針2026-11-18confirmed2026-12-01godot版向けに改訂2026-12-15gdscript版へ更新)のまま変えない。

## 1. 移行の進め方

- GDScript全面移行は完了した。移植は層ごとに行い、`game/core/combat/`・`game/core/run/`（[Issue #69](https://github.com/elizabeeeth555/throne-of-succession-game/issues/69)）、`game/content/`（[Issue #70](https://github.com/elizabeeeth555/throne-of-succession-game/issues/70)）、画面（`game/`直下の`main.gd`・`run_save_file.gd`と`Screens/`・`Dialogs/`・`Media/`・`Text/`・`Ui/`。[Issue #71](https://github.com/elizabeeeth555/throne-of-succession-game/issues/71)）の順に切り替えた。
- C#・.NET（`.cs`・`.csproj`・`.sln`・`global.json`・`project.godot`の`[dotnet]`）はrepoから除いた。Godotは標準版（.NETなし）を使う。新しいコードはGDScriptだけで書く。
- CIは`check.yml`でGUT（`tools/test_gut.sh`）と、インポート・全シーンの読み込み・全スクリプトのコンパイル（`tools/verify_load.sh`）を回す。

## 2. 置き場所

GDScriptは`game/`（Godotプロジェクトの`res://`）の中に置く。

```
game/
  core/            ルール・状態遷移・カード効果・マナ・ボスの判断（移行前の`core/`相当）
    combat/        戦闘（Battle・マナ袋・支払い・待機効果・敵ターン・ボスの判断・乱数）
    run/           ラン（RunState・マップ・英雄選択・保存／復元）
  content/         コアの型で定義するゲームの中身（移行前の`content/`相当）
    cards/         カードの定義（カタログ・効果・待機効果・待機効果のキー）
    enemies/       敵の定義・行動の選び方・特性・マップの敵の候補表
    heroes/        英雄の流派ごとの初期構成・名前と容姿のもと
    text/          カード・待機効果・特性・刻印の表示用の文
    run/           保存データを読むときの照合先
  main.gd / run_save_file.gd   起動シーンの進行（画面の切り替え・自動保存・プレイ時間）と、保存データのファイルの読み書き
  Screens/ Parts/ Dialogs/ …   画面・部品・モーダル（表示と入力。[UI_CONVENTIONS] §2）。.gdは同名の.tscnと同じフォルダ
  Media/ Text/ Ui/             素材の引き口・画面に出す語と戦闘ログの文・色と部品の組み立て（コード生成の画面が使う）
  test/
    unit/          GUTのテスト（test_*.gd）。core／contentのテストはここ
    fixtures/      テストが読むデータ（移行前の版が書いた保存データなど。`fixtures/run_save/`）
  addons/gut/      GUT（外部コード。編集しない）
  .gutconfig.json  GUTの設定
```

- **`game/core/`・`game/content/`は`Node`・シーン・`Input`・`get_tree()`などシーンツリーへの依存を持たない。** `RefCounted`か`Resource`派生で書き、乱数・時刻は外から渡す。ルール判断はここ、画面は表示と入力だけ（依存方向は`Screens`等 → `content` → `core`）。
- テストは`game/test/unit/`の下に、対象の置き場所と同じ階層で並べる（例：`game/core/mana/pool.gd` → `game/test/unit/core/mana/test_pool.gd`）。
- 新しいフォルダが必要になったら、この表を更新する。

## 3. 命名

| 対象 | 規則 | 例 |
|---|---|---|
| ファイル | `snake_case.gd` | `card_instance.gd` |
| `class_name` | `PascalCase`。**ファイル名のsnake_caseをPascalCaseにしたもの**に一致させる | `card_instance.gd` → `CardInstance` |
| 画面・部品・モーダルのスクリプト | 対応する`.tscn`と同じ階層で同名。`class_name`はUI_CONVENTIONS §3の語（`〜Screen`・`〜View`・`〜Dialog`） | `title_screen.gd` ＝ `TitleScreen`（`.tscn`は従来どおりPascalCase名） |
| テスト | ファイル`test_<対象>.gd`、`extends GutTest`。`class_name`は付けない。関数は`test_<振る舞い>` | `test_pool.gd`・`func test_spend_reduces_total()` |
| 関数・変数・シグナル | `snake_case`。シグナルは過去形（`card_played`）か要求（`new_run_requested`） | |
| 定数・enum値 | `CONSTANT_CASE`。enum名は`PascalCase` | `MAX_HAND_SIZE` |
| 非公開メンバー | 先頭`_` | `_resume_button` |

- `class_name`はプロジェクト全体で一意。**Godot組み込みのクラス名（`Node`・`Timer`・`Resource`など）と同名にしない。**
- 識別子は英語、コメントは日本語で「なぜ」を書く。マイルストーン名・PoCなど開発段階の語を書かない（CODING_STANDARDSと同じ）。
- 型注釈を付ける（引数・戻り値・変数）。`.gd`はタブでインデントする（`.editorconfig`）。

## 4. テスト（GUT）

- フレームワークは**GUT 9.7.1**。`game/addons/gut/`に取り込み済み（版・取得元・tarballのsha256は`tools/gut-version`）。プラグインは`project.godot`で有効化済み。更新は`tools/gut-version`の更新と`addons/gut/`の丸ごと置換を1PRで行う。
- 実行：`GODOT=<godot実行ファイル> tools/test_gut.sh`（headless。`tools/godot-version`の版を`tools/install_godot.sh`で取得できる）。GUTの失敗、テスト0件、`SCRIPT ERROR`のいずれかで非ゼロ終了する。CIは`godot.yml`の`gut`ジョブ。
- ルール変更は`game/core/`・`game/content/`のGUTテストで検証する（Godotのシーンを開かない）。

## 5. 移植したcoreの約束（`game/core/`）

- **例外を使わない。** 誤った入力でも落とさず、次の形で返す。呼び出し側（画面・保存の読み込み）が理由を見て扱える。
  - 作る：`static create(...)`が不正なら`push_error`して`null`（コンストラクタに検証を持たせない）。
  - 操作：成功なら空文字、失敗なら理由の文字列（`Battle.end_turn`・`RunState.move_to`など）。結果の種類が要るものは結果の型で返す（`PlayOutcome`・`EnemyStepResult`）。
  - 保存データの読み込み：`RunSave.read`は例外を投げず、`RunSaveLoad`の`status`で`CORRUPT`・`VERSION_MISMATCH`を返す（読み込みの検証は`validate_*`が理由を返し、エラー出力は出さない）。
- **読み取り専用の公開。** 内部の配列は書き換えさせない。公開するプロパティは、内部の配列の`make_read_only()`した写しを返すか、作成時に`make_read_only()`にする。
- **符号なし64ビット**（乱数の種・乱数の状態）は符号付き整数のビット列で持つ（GDScriptの整数は符号付き64ビットで、桁あふれは折り返す）。右シフトは算術シフトなので`DeterministicRandom._ushr`を使う。保存データでは符号なしの10進で書く。
- **保存データのJSONは`StrictJson`で読み書きする。** Godot組み込みの`JSON`は数を倍精度の小数にするため、2の53乗を超える整数が丸められる。保存形式（キー・列挙の名前・値の型）は移行前のC#版と同じ形式から始まり、版（`RunSave.VERSION`）を変える変更は保存データの構成・意味を変えるときだけ（版2：カード獲得・報酬 #58で次の個体ID`nextCardId`を追加。版1の保存データは再開できない）。
- ラムダは外の変数を値で捉える。呼び出しで書き換えたい値は`Array`・`Dictionary`に入れて共有する。
- コアのテストは`content`に依存させない。テストで使う敵・カード・初期構成はテスト側に置く（`game/test/unit/core/**/*_test_support.gd`）。

## 6. 移植したcontentの約束（`game/content/`）

- 呼び出し側から見た形はcoreの約束（§5）と同じ：作るものは`static create(...)`が不正なら`push_error`して`null`、引くものは見つからなければ`push_error`して`null`か空文字（`CardCatalog.get_definition`・`EnemyRoster.name_of`）。表示用の文（`text/`）は、文を持たない効果・特性・刻印では`push_error`して空文字を返す。「ないかもしれない」ことが通常の問い合わせ（`EnemyCatalog.find`・`TraitText.state_of`）は、エラーにせず`null`を返す。
- 定義の一覧は`static var`で持つ（`CardCatalog.slash`・`EnemyCatalog.first_king`）。宣言の順に初期化されるので、他の定義が使うものを先に書く。`all()`は読み取り専用の配列を返す。Objectの`get`と衝突するので、カタログの検索は`get_definition`と呼ぶ。
- IDは`String`で持つ（§5のcoreと同じ）。カードが付ける待機効果のキーは`PendingEffectKeys`の定数。
- 移行前のC#の`record`の等値は引き継がなかった。待機効果・特性は同一性（`same`／`has`）で比べる。
- 待機効果を付ける効果は、`CardEffect.declares_pending_effect`・`pending_effect_key`・`has_immediate_effect`で宣言する（移行前の`IPendingEffectSource`の代わり）。

## 7. 移植した画面の約束（`game/`の画面・`main.gd`）

- 画面の方式（コード構築／シーン方式）は移行前のまま：タイトル（`TitleScreen.tscn`）と破棄確認（`DiscardConfirmDialog.tscn`）はシーン、ほかはコード構築。言語の置き換えでは見た目・操作・保存データを変えない。
- 画面の作り方は`static func create(...)`（引数の`Callable`は押されたときに呼ぶ通知）。`Action`の代わりに`Callable`を渡し、押されたボタンを含む画面を処理中に解放しないよう、画面の切り替え・描き直しは`call_deferred()`で行う。
- 失敗は例外にしない（§5）。ランへの操作は理由の文字列（`RunState.move_to`など）が返るので、空でなければ`push_error`する。ファイルの読み書き（`RunSaveFile`）も理由の文字列で返す。
- 敵ターンの間合いは`SceneTreeTimer`への`await`ではなく、画面の子の`Timer`で取る（画面が解放されたとき、`await`の続きが解放済みの画面で再開してエラーにならないように）。
- ラムダは外の変数を値で捉える（§5）。画面が後から持つ値（開いているモーダルなど）は、ラムダに捉えさせず、メンバー変数に持つ。
- プレイ時間は`Time.get_ticks_usec()`で測り、ランには100ナノ秒単位の刻み（`RunState.TICKS_PER_SECOND`）で加える。
- GUTで確かめるのは、シーンを開かずに呼べる部分（表示用の語・戦闘ログの文・保存データのファイル）。画面そのものは`tools/verify_load.sh`（全スクリプトのコンパイルと全シーンの読み込み）と、`tools/capture.sh`のスクリーンショットで確かめる。
