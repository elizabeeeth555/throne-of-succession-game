# UI_CURRENT_SCREENS — 現行画面の記録と移行状況（全画面シーン方式への移行）

> 記録時点：main `83d0a97`（2026-12-12）、移行状況の更新は2026-12-15（勝利報酬・カード獲得イベントの新規画面は[Issue #58](https://github.com/elizabeeeth555/throne-of-succession-game/issues/58)、GDScript移行完了、英雄選択のシーン化、マップ・リザルトのシーン化、戦闘画面のシーン化。[Issue #71](https://github.com/elizabeeeth555/throne-of-succession-game/issues/71)・[#62](https://github.com/elizabeeeth555/throne-of-succession-game/issues/62)・[#63](https://github.com/elizabeeeth555/throne-of-succession-game/issues/63)・[#64](https://github.com/elizabeeeth555/throne-of-succession-game/issues/64)・[#65](https://github.com/elizabeeeth555/throne-of-succession-game/issues/65)）。**全画面（タイトル・英雄選択・マップ・戦闘・リザルト）のシーン化が完了した**（#65）。画面は**GDScriptで書き、画面はすべてシーン、シーンではないのは戦闘中に重ねるモーダル3つ（ラン中メニュー・マナ保存・戦闘ログ。`Modal`派生のコード構築）だけ**（カード使用は#109でシーン化）（`game/Screens/*.gd`・`game/Dialogs/*.gd`）。シーン方式への移行前後を比較し、操作が欠けていないことを確かめるための記録。画面の仕様は[SPEC](SPEC.md)、承認済みモックは[mockups/m4](mockups/m4/README.md)が正本で、ここでは再定義しない。規約は[UI_CONVENTIONS](UI_CONVENTIONS.md)。

## スクリーンショットについて

- 記録時点（2026-12-12）の環境にはGodotがなく、スクリーンショットは取得できていなかった。GDScript移行（#71）で、Godotを仮想ディスプレイ（Xvfb）上で動かして取得できるようになった（`tools/capture.sh`）。
- GDScript移行の前後（C#版とGDScript版）の主要画面は、[screenshots/gdscript-migration](screenshots/gdscript-migration/)に置いた（`before/`＝C#版、`after/`＝GDScript版。1366×768）。同じ乱数の種・同じ操作で撮った画面は、2枚のPNGが**ピクセル単位で一致**する（英雄選択は候補の名前が乱数、結果画面はプレイ時間の秒が実時間のため、その部分だけ違う）。
- 英雄選択の移行前後（#62）は`before-scene-migration/hero_select_*.png`・`after-scene-migration/hero_select_*.png`（未選択・選択中。同じ乱数の種）。2枚の差はチャンネル値1以内（アンチエイリアス程度）で、見た目は一致している。
- マップの移行前後（#63）は`before-scene-migration/map_*.png`・`after-scene-migration/map_*.png`（`start`＝出発前、`mid`＝5マス進行後、`event`＝戦闘以外のマスのイベント画面、`detail`＝移動確認。同じ英雄・同じ乱数の種）。差は「13 王門の支度場」のマスの幅（移行前は文字の最小幅で90px、移行後はスロットどおり78px）と、エリート敵名のアンチエイリアス程度。
- リザルトの移行前後（#64）は`before-scene-migration/result_*.png`・`after-scene-migration/result_*.png`（`victory`＝勝利、`defeat`＝敗北、`mutual`＝相打ち、`retired`＝リタイア。同じ英雄・同じ乱数の種・プレイ時間12:34）。2枚の差はチャンネル値1以内（アンチエイリアス程度）で、見た目は一致している。
- 戦闘の移行前後（#65）は`before-scene-migration/battle_*.png`・`after-scene-migration/battle_*.png`（同じ英雄・同じ乱数の種777・同じ自動操作。`normal_`＝通常戦（煤刃の衛兵）、`king_`＝王戦（初代王）。`start`＝開始直後、`played`＝カードを1枚使った後、`enemy`＝敵の手番の最初の行動後、`mid`＝2ターン進行後、`over`＝決着（通常戦は勝利、王戦は敗北）、`error`＝敵の進行のエラー表示、`log`＝戦闘ログ、`play_dialog`＝カード使用。画像は開発用パネルを隠して撮ったもの。`_dev`付きの2組は開発用パネルを出したままのもので、移行前は開発用パネルの高さが画面の下端まで伸びていたのを、移行後は中身の高さに縮めた点が違う）。開発用パネルを隠した10組は、2枚の差がチャンネル値1以内（アンチエイリアス程度）で、見た目は一致している。
- シーン方式への移行前後の比較は、移行する画面のIssueで`docs/screenshots/before-scene-migration/`・`after-scene-migration/`へ追加する（上の`gdscript-migration/after/`を、シーン方式移行前の記録として使ってよい）。画像を追加するPRは、ファイルサイズに注意する（PNGのまま。加工しない）。

## 画面一覧と移行状況

| 画面 | クラス（`game/Screens/`） | 実装の方式 | シーン方式への移行状況 | 画像 |
|---|---|---|---|---|
| タイトル | `TitleScreen`（`Screens/TitleScreen.tscn`＋`title_screen.gd`、確認は`Dialogs/DiscardConfirmDialog.tscn`＋`discard_confirm_dialog.gd`） | シーン（スクリプトはGDScript。#71で`.cs`→`.gd`に付け替え） | 移行済み（#61。目視はユーザー確認待ち） | 取得済み |
| 英雄選択 | `HeroSelectScreen`（`Screens/HeroSelectScreen.tscn`＋`hero_select_screen.gd`、候補カードは部品`Parts/HeroCandidateCard.tscn`＋`hero_candidate_card.gd`） | シーン | 移行済み（#62。目視はユーザー確認待ち） | 取得済み |
| マップ | `MapScreen`（`Screens/MapScreen.tscn`＋`map_screen.gd`、マスは部品`Parts/MapNodeButton.tscn`＋`map_node_button.gd`、線は`Screens/map_link_layer.gd`、移動確認は`Dialogs/MapNodeDetailDialog.tscn`、イベント画面は`Dialogs/MapEventDialog.tscn`、王の情報は`Dialogs/KingInfoDialog.tscn`＋`king_info_dialog.gd`） | シーン | 移行済み（#63。M4-MAP-002の閲覧・カメラ・王情報を#108で追加。目視はユーザー確認待ち。ラン中メニューは下の`RunMenu`のまま。スクリーンショットは`screenshots/map-camera/`） | 取得済み |
| 戦闘 | `BattleScreen`（`Screens/BattleScreen.tscn`＋`battle_screen.gd`。部品は`Parts/`の`CardView`・`EnemyPlayableView`・`TraitView`・`EnemyManaPanel`（＋`ManaOrbRow`）・`PendingEffectChips`（＋`PendingEffectChip`）・`ManaOrb`・`ArtFrame`・`DevPanel`。繰り返し要素は`Ui/part_sync.gd`のIDで使い回す） | シーン | 移行済み（#65。全画面シーン化の最後。目視はユーザー確認待ち。#109で左下に刻印、マナのホバー詳細・短い移動演出、カード使用の1画面化。スクリーンショットは`screenshots/battle-ui/`。重ねるモーダルのうちラン中メニュー・マナ保存・戦闘ログはコード構築のまま） | 取得済み |
| 勝利報酬 | `RewardScreen`（`Screens/RewardScreen.tscn`＋`reward_screen.gd`。候補の提示・選択・交換の入力は部品`Parts/CardOfferPanel.tscn`＋`card_offer_panel.gd`、カードは部品`Parts/RewardCardButton.tscn`（交換の一覧は小さい版`Parts/OwnedCardButton.tscn`）、交換は`Dialogs/ExchangeDialog.tscn`＋`exchange_dialog.gd`。#58） | シーン | 新規（シーン方式。目視はユーザー確認待ち。スクリーンショットは`screenshots/reward/`） | 取得済み |
| カード獲得イベント | `CardEventScreen`（`Screens/CardEventScreen.tscn`＋`card_event_screen.gd`。候補・交換は上の`CardOfferPanel`・`ExchangeDialog`を共有。#58） | シーン | 新規（シーン方式。目視はユーザー確認待ち）。マップ上の「準備中」のイベント画面（`MapEventDialog`）は、カード獲得のマスでは出さない | 取得済み |
| マナ工房 | `ManaWorkshopScreen`（`Screens/ManaWorkshopScreen.tscn`＋`mana_workshop_screen.gd`。袋のマナは`ManaChoiceButton`部品。#90） | シーン | 新規（シーン方式・機能優先の最小構成。モック寄せはスライス6。目視はユーザー確認待ち）。マナ工房のマスでは`MapEventDialog`を出さずこの画面へ移る | 取得済み |
| 刻印工房 | `InscriptionWorkshopScreen`（`Screens/InscriptionWorkshopScreen.tscn`＋`inscription_workshop_screen.gd`。#94） | シーン | 新規（シーン方式・機能優先の最小構成。モック寄せはスライス6。目視はユーザー確認待ち）。刻印工房のマスでは`MapEventDialog`を出さずこの画面へ移る。条件の段階と効果の段階は同じシーンで、条件の確定後はランの状態から画面を出し直す | 取得済み |
| 行商人 | `MerchantScreen`（`Screens/MerchantScreen.tscn`＋`merchant_screen.gd`。商品・強化対象のカードは部品`Parts/RewardCardButton.tscn`（強化の一覧は小さい版`OwnedCardButton.tscn`）、上限での交換は`Dialogs/ExchangeDialog.tscn`、退店の確認は`Dialogs/LeaveShopDialog.tscn`＋`leave_shop_dialog.gd`。#97） | シーン | 新規（シーン方式・機能優先の最小構成。モック寄せはスライス6。目視はユーザー確認待ち。スクリーンショットは`screenshots/merchant/`）。行商人のマスでは`MapEventDialog`を出さずこの画面へ移る。商品／強化の2タブで、購入・強化・リロール・補充は画面を出し直さず店内で表示を更新する | 取得済み |
| 治癒の泉 | `SpringScreen`（`Screens/SpringScreen.tscn`＋`spring_screen.gd`。退場の確認は`Dialogs/LeaveSpringDialog.tscn`＋`leave_spring_dialog.gd`。#98） | シーン | 新規（シーン方式・機能優先の最小構成。モック寄せはスライス6。目視はユーザー確認待ち。スクリーンショットは`screenshots/healing-spring/`）。治癒の泉のマスでは`MapEventDialog`を出さずこの画面へ移る。入場時の無料回復の結果を文言で出し、有料回復は画面を出し直さず泉で表示を更新する | 取得済み |
| 王門の支度場 | `KingsGateScreen`（`Screens/KingsGateScreen.tscn`＋`kings_gate_screen.gd`。「王座の間へ進む」の確認は`Dialogs/AdvanceThroneDialog.tscn`＋`advance_throne_dialog.gd`、編成は既存の`DeckDialog`。行商人・泉は上の`MerchantScreen`・`SpringScreen`をそのまま使う。#99） | シーン | 新規（シーン方式・機能優先の最小構成。モック寄せはスライス6。目視はユーザー確認待ち。スクリーンショットは`screenshots/kings-gate/`）。王門のマスでは`MapEventDialog`を出さずこの画面（広間）へ移る。行商人・泉・編成を何度でも利用でき、各施設画面の「王門へ戻る」は確認なし。商品・購入済み枠・泉の無料回復の記録は王門にいる間ランが保持する（保存しない。王門の中は保存地点ではない）。確認の確定で王戦の開始待ちへ入り、以後支度場へは戻れない |
| 編成 | `DeckDialog`（`Dialogs/DeckDialog.tscn`＋`deck_dialog.gd`。カードは小さい版の部品`Parts/OwnedCardButton.tscn`を個体IDで使い回す。マップの`HeroPanel`内「編成」ボタン`DeckButton`から開く。#59） | シーン | 新規（シーン方式のモーダル。目視はユーザー確認待ち。スクリーンショットは`screenshots/deck/`） | 取得済み |
| ラン結果 | `ResultScreen`（`Screens/ResultScreen.tscn`＋`result_screen.gd`） | シーン | 移行済み（#64。目視はユーザー確認待ち） | 取得済み |
| ラン中メニュー | `RunMenu`（`Modal`派生。`run_menu.gd`。マップ・戦闘が共有） | コード生成（GDScript） | 未移行（#65では対象外。マップと戦闘が共有するモーダルで、シーン化は別Issueにする） | 取得済み |
| カード使用 | `PlayDialog`（`Dialogs/PlayDialog.tscn`＋`play_dialog.gd`。詳細は部品`Parts/CardDetail.tscn`、支払いの枠は`Parts/PaymentSlotSection.tscn`、追加選択は`Parts/ManaChoiceSection.tscn`・`ManaChoiceButton.tscn`） | シーン | 移行済み（#109。旧コード構築の支払いモーダルと、カード拡充 #57 の必要選択ダイアログ`PlayChoiceDialog`を1画面に統合。目視はユーザー確認待ち。スクリーンショットは`screenshots/battle-ui/`） | 取得済み |
| マナ保存の選択 | `SaveDialog`（`Modal`派生。`save_dialog.gd`） | コード生成（GDScript） | 未移行 | 取得済み |
| 戦闘ログ | `LogDialog`（`Modal`派生。`log_dialog.gd`） | コード生成（GDScript） | 未移行 | 取得済み |

共通の選択状態（M4-UI-002、#110）：選んで確定する項目（候補カード・流派・英雄候補・工房の選択肢・行商人の商品とタブ・編成と交換のカード）は`Ui/choice_state.gd`（`ChoiceState`）で見た目を揃える。選択中＝金枠（`SelectedCandidateCard`）と✓（部品に`TickBadge`が無ければ共通部品`Parts/TickBadge.tscn`を足す。行商人のタブは✓なし）、解除＝同じ項目の再クリックで元の見た目、押せない未選択＝減光（濃さはThemeの`CandidateCard/constants/disabled_alpha_percent`）、押せない選択中（確定済みの選択）＝金枠のまま減光しない。マナ工房の袋のマナ（`ManaChoiceButton`）の選べない玉も同じ減光。流派は中立色の紋章（`assets/ui/emblems/`のSVG。カード獲得の流派ボタンの`icon`）と名前で示し、マナ色を使わない。スクリーンショットは`screenshots/ui-common/`。

共通（コード生成のモーダル3つ）：枠と暗幕は`Ui/modal.gd`、色は`Ui/palette.gd`、部品の見た目は`Ui/widgets.gd`で組み立てている。画面の切り替えは`main.gd`の`_show(screen)`で、画面を丸ごと差し替える。

## 画面ごとの構成と主要操作

### タイトル（M4-RUN-001）

- 構成：小見出し「THRONE OF SUCCESSION」、題字「継戦の王座」、ボタン3つ（縦並び、中央）、「続きから」の下に補足文。
- 操作：
  - 「新しいランを始める」→ 英雄選択へ。保存データがあるときは**破棄の確認**を経る。
  - 「続きから」→ 中断したランを再開。再開できる保存データがあるときだけ押せる（補足文に概要または再開できない理由）。
  - 「設定（準備中）」→ 項目のみ（中身なし）。

### 英雄選択（M4-RUN-001）

- 構成：見出し「英雄を選択」、候補3人（力・護・技。立ち絵・流派・名前・初期固有カード・初期刻印）、共通の初期構成（「基本カード 4枚」「マナ袋」）、「立ち絵・名前は仮表示」の注記。
- 操作：候補を1人選ぶ（選択中に✓）。「冒険を始める」は未選択では押せず、押したら追加確認なしでラン開始。

### マップ（M4-MAP-001・M4-MAP-002）

- 構成：左上マップ名（「THRONE OF SUCCESSION」「王への道」）、上部の進行、右上の所持金と「メニュー」、中央のマスと接続線、「現在地」の表示、左下の英雄パネル（名前・HP・デッキ・袋・撃破数）、下中央の「編成」、右下のカメラ切替ボタン。通過したマス・閉じたマスの区別。マスは種類の仮アイコン（1文字）で、名称（番号と種類）は移動確認の詳細とツールチップに出す。マスの置き場所はシーンの`MapViewport/MapView/Slots`以下（`Slot_行_枝`）に24個あり、エディタで動かせる。
- カメラ（M4-MAP-002）：全マップを公開（霧なし）。マスと線は`MapView`の中にあり、ホイールでズーム（1.0〜`max_zoom`）、背景ドラッグで横移動。HUDは固定。右下のボタンは、現在地中心・最大拡大のときは「全体表示」、それ以外（全体表示・中間倍率・横移動の後）は「現在地」で、押すと切り替わる。画面を開くたび（イベント終了後を含む）現在地中心から始まる。
- 王の情報（M4-MAP-002）：王のマスは遠景でも押せ、閲覧専用のモーダル（`KingInfoDialog`）で名前・王立ち絵（素材がなければ仮表示）・デッキとカード強化・マナ袋と強化マナ・刻印を出す。HP・固有能力・抽選順は出さない。王のマスから移動・戦闘開始はしない。
- 所持品の閲覧（M4-UI-002）：独立イベント画面（カード獲得、マナ工房、刻印工房、行商人、泉、王門）の右上「所持品」ボタン（部品`Parts/RunViewButton.tscn`）で、閲覧専用の`DeckDialog`（`create_view`）を開く。デッキ・控え・恒久袋・刻印（条件と効果の詳細）・HPと所持金を出し、カードは押せず減光もしない。閉じても画面の選択状態は変わらない。スクリーンショットは`screenshots/balance-ux/`。
- 編成（M4-DECK-001）：下中央の「編成」ボタンで編成モーダル（`DeckDialog`）を開く。マスを選ぶ段階（マップ滞在時）だけ押せ、戦闘・イベント画面の間は押せない。モーダルは戦闘デッキ5枚（編成順）と控えを区別して並べ、恒久袋と刻印は閲覧のみ。カードを2回順に選ぶと位置が入れ替わる（同領域は並べ替え、デッキと控えは交換）。1回目の選択は金枠、同じカードの再クリックで解除。成立した時点で反映・保存し、保存ボタンはない。「閉じる」は未確定の選択を解除するだけ。戦闘の手札の表示順は編成順。
- 操作：選べる次のマスをクリック → 移動確認 → そのマスの画面。戦闘のマスは確認後すぐ戦闘画面。戦闘以外のマスは、イベント画面（見出しと「通過する」）を上に重ねる（カード獲得のマスは、マップではなく専用画面`CardEventScreen`へ移る）。「メニュー」でラン中メニュー（イベント表示中も開ける）。

### 勝利報酬（M4-REWARD-001）

- 構成：見出し「戦闘に勝利」、受け取った通貨（通常戦＋20・エリート＋35）、所持金・HP、カード候補（最大3枚。名前・コスト・種類・流派・絵・効果）、「見送る」「獲得する」、右上「メニュー」。
- 操作：候補を1枚選ぶ（金枠と✓。同じ候補を押すと解除）。選ぶまで「獲得する」は押せない。獲得か見送りでマップへ戻る。所持カードが上限（9枚）のときは「獲得する」の後に交換ダイアログ（デッキと控えから手放す1枚を選ぶ。選択は金枠、再クリックで解除、未選択では「交換する」を押せない。「キャンセル」は構成も提示も選択も変えない）。報酬選択中は保存しない。

### カード獲得イベント（M4-REWARD-001）

- 構成：見出し「カード獲得」、流派（力・護・技）の3ボタン（中立色の紋章と名前）、候補（流派を選ぶ前は「流派を選ぶと、候補が決まります」）、「見送る」「獲得する」、右上「メニュー」。
- 操作：流派を押すと、その流派の通常候補（とレア）が確定し、流派は変えられない（3ボタンは押せなくなり、選んだ流派だけ金枠と✓、ほかは減光）。候補の選択・獲得・交換は勝利報酬と同じ。流派を選ぶ前でも「見送る」で見送れる。

### 戦闘（M4-UI-001）

- 構成：ヘッダーと右上「メニュー」、敵（名前・HP・バリア・待機効果チップ・公開カード5枚まで・特性パネル・立ち絵）、英雄（HP・バリア・待機効果チップ）、使えるマナ／プール／袋の表示、手札（`CardView`）、右上の敵マナ欄（`EnemyManaPanel`：当ターン・持越・抽選順「次／+1／+2／+3」）、右側の「戦闘ログ」ボタン、手番の表示、右下「ターン終了 →」。敵の進行のエラー表示と決着の表示は、シーン内の非表示ノードで切り替える。開発ビルドのみ開発用パネル（`DevPanel`。F3で切り替え）。盤面の枠・手札置き場・各パネルの位置はシーンのノード（`HandContainer`・`EnemyPlayables`・`ManaTrayCenter`・`BagPanel`・`HeroPanel`など）で、エディタで動かせる。
- 操作：
  - 手札のカードを押す → カード使用モーダル（`PlayDialog`）。使えないカードは押せない。使用済みは表示で区別。
  - 使う前に選ぶものがあるカード（天尽の追加の支払い、点火の返却対象、剥奪の破壊対象、調律・再編の対象と色）は、同じモーダルの支払いの下で選ぶ。選び終えるまで使用は押せず、キャンセルでは何も変えない。
  - 左下の英雄欄に刻印（条件と効果の文。収まらない分は指したときの詳細）。使えるマナ・プール・袋の玉は指すと詳細を出し、新しく使えるようになったマナは短い移動演出で入る。
  - 「ターン終了 →」→ マナ保存の選択モーダル（`SaveDialog`。0〜上限個を確定）→ 敵の手番。
  - 「戦闘ログ」→ ログ一覧（`LogDialog`）。「メニュー」→ ラン中メニュー。
  - 決着後：「マップへ戻る」（勝利）／「ランを終える」（敗北）、「戦闘ログを見る」。敵の進行でエラーが出たときは「ランをやめる」。

### ラン結果（M4-RUN-003）

- 構成：見出し「ランの結果」、結果・終了地点・英雄・最終到達マス・撃破数・プレイ時間・最終デッキ・控え・恒久袋・刻印の一覧（文字）。
- 操作：「タイトルへ戻る」「新しいランを始める」（どちらも追加確認なし）。

### ラン中メニュー（M4-RUN-004、モーダル）

- 項目：「ゲームに戻る」「設定」「中断してタイトルへ」「リタイア」。中断・リタイアは確認を経る（中断は最後の保存地点から再開、リタイアは再開できなくなる）。

### カード使用（M4-UI-001、モーダル）

- 構成：上からカードの詳細（全カード同じ大きさ。分岐術は枝ごとの行で、払う色の枝を強調）、枠ごとの支払いの選択、必要なときだけ追加選択（天尽の追加の支払い・点火・調律・再編・剥奪の対象など）、キャンセル／使用。
- 操作：枠ごとにマナを選ぶ（実質1通りの枠は自動で埋まる）。支払いを選び終えると追加選択が出る（天尽の追加は初期未選択）。選び終えるまで「使用」は押せない。キャンセルでは何も変えない。

### マナ保存の選択（M4-UI-001、モーダル）

- 操作：保存するマナを個別に選び・外し、0〜上限個で確定。前ターン持ち越し分は候補に出ない。キャンセルでは何も変えない。

### 戦闘ログ（M4-UI-001、モーダル）

- 構成：古い順の一覧で、開いた時点の最新位置までスクロール。操作：「閉じる」。

## 移行前後の比較の手順

1. 移行する画面について、上の「構成」「操作」の項目が移行後にも揃っているか確認する（欠落があれば移行PRで説明）。
2. 移行前後のスクリーンショットを並べて比較する（配置の差はユーザーのエディタ調整で詰める）。
3. 移行状況の表を更新する（方式：シーン、移行状況：移行済み、画像：取得済み）。
