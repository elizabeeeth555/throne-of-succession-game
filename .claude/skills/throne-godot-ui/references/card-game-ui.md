# カードゲームUIのパターン

## 手札

- 手札は、シーン内の`HBoxContainer`（または扇状配置が必要なら専用の`Container`派生）に、**カード部品シーン**（`CardView.tscn`）を並べる。
- 手札の更新は差分で行う：カードIDで既存の`CardView`と対応づけ、増えた分は`instantiate()`、減った分は`queue_free()`、残った分は`bind()`し直す。毎回全消去しない（Tweenやフォーカスが途切れる）。
- 手札の枚数・並び・使用可否はcoreの状態から導く。画面が「使えるか」を自前で計算しない。coreが答えるものをそのまま映す（既存の`PaymentSelection`・`PoolSaveSelection`と同じ）。

## カード部品シーン

- `CardView.tscn`：ルートは`Button`か`PanelContainer`。子に名前・コスト・種類・絵・効果のノード（`%NameLabel`など）を置く。見た目の差（流派色・使用済み・使用不可）は**Theme Type Variation**かThemeのstateで出す。スクリプトは`card_view.gd`（`class_name CardView`）。
- GDScriptは`bind(card: CardInstance, is_used: bool, is_playable: bool) -> void`でテキストと状態を反映する。入力は、ルートが`Button`なら組み込みの`pressed`シグナルを親が直接購読する。同名の`signal pressed`を自作して組み込みを隠さない。独自シグナルが要る場合は`card_selected`のような別名で宣言する。親（手札）が受けてcoreを呼ぶ。
- 同じ部品を手札・報酬・デッキ一覧で使い回す。見た目が違うだけの別部品を増やさない。

## モーダル

- モーダルは**部品シーン**（`xxxDialog.tscn`、スクリプトは`xxx_dialog.gd`・`class_name XxxDialog`）。ルートは画面全面のアンカーを持つ`Control`、中に暗幕（`ColorRect`・`mouse_filter = Stop`で背景操作を止める）と、`CenterContainer`＋`PanelContainer`の枠を置く。
- 共通の枠（暗幕・枠・閉じる）は基底のモーダルシーンを継承（Inherited Scene）か、中身を差し込む`Container`として共通化する。コード構築の`Ui/modal.gd`のシーン化は、画面のシーン化と同じ単位で行う。
- 開く：呼び出し側が`instantiate()`して画面の最上位に`add_child`。閉じる：結果を**シグナル**で返し、呼び出し側が`queue_free()`。モーダル内でcoreを直接操作しない。
- モーダル表示中の入力ブロックは暗幕の`mouse_filter`で行う。フォーカスを持つキー操作は、開いたときに先頭のボタンへ`grab_focus()`。
- 押されたボタンが自分の所属するモーダルを消す処理は`call_deferred`で遅らせる。

## Tween

- `create_tween()`で作る（ノードに紐づき、ノード破棄で止まる）。`tween_property(node, "modulate:a", 1.0, fade_time)`のように、**数値（時間・移動量）はGDScriptにハードコードせず**、`@export`かThemeの定数に出す。
- 状態の正はcoreにある。Tweenは**見た目だけ**。アニメーション中にcoreの状態が変わっても結果が壊れないよう、終了時に最終状態へ必ずスナップする。
- 同じプロパティへの重複Tweenは、前のTweenを`kill()`してから作る。
- 入力を止めたい長いアニメーションは、止める期間をシグナル（開始・完了）で明示し、完了を待てずに画面が破棄されても進行が詰まらないようにする。
- 画面遷移のフェード等は`Main`側で行い、各画面に持たせない。
