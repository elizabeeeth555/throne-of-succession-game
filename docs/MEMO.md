# MEMO — 未確定事項と次の壁打ち

> 未決事項だけを扱う。確定仕様は[SPEC](SPEC.md)、全体計画は[ROADMAP](ROADMAP.md)、具体作業は[Issue](https://github.com/elizabeeeth555/throne-of-succession/issues)、結果はPR・CI。作業中のメモは[PROJECT](PROJECT.md)と[WORKFLOW](WORKFLOW.md)に従う。過去の案は現行仕様ではない。

### M-037 ゲームエンジン・Claude Codeへの移行検討

- 方針：ゲームエンジンへの移行と実装担当のClaude Codeへの変更を検討する。具体的な時期・移植範囲・リポジトリ構成・開発手順は未確定。既存Web版は比較・検証用の成果として保護する。
- **合意済み移行戦略（2026-11-30）**：C案。既存M2の戦闘コアを部分移植し、既知の戦闘ルールで移植の正しさを検証してからM4へ拡張する。M2全体の再現は目的としない。M4統合時にM2固有の仕様が残存・混入しないよう、検証用の旧ルール・データとM4の正式仕様を確実に切り分ける。既存Web版と履歴は保護する。M4はSPECのM4対象スコープを正本とし、旧試遊仕様を自動適用しない。
- 具体化案（未承認）：共通戦闘コアと検証専用M2ルール・データ・テストを分離し、M4実行経路からM2固有実装への依存をなくす。M2の交換・連戦・画面UIは原則移植対象外。共通化範囲・データ／アセンブリ境界・M4統合時の除外確認方法は設計時に決める。M4未決事項はM-036に従い、旧挙動で補完しない。
- **暫定採用（2026-11-30・ユーザー合意）**：Godot＋C#を第一候補とし、Godotを先行して小規模な適性検証PoCを行う。問題がなければユーザー判断で正式採用し、課題があればUnity＋C#等の比較に戻る。C#の独立戦闘コアを推奨構成とする。エンジン・言語の正式採用、実装着手は未承認。
- 根拠：Web配信必須を撤廃（M-012）。Claudeの独立再評価（main c022bd0172c3a383ed6b6ee76f1abf8f09832e3d、MEMO 98289921e4c05aebae60eef0f7e3323780945f11、テンプレート 812b6cf）でGodot＋C# 80/100、Unity＋C# 74/100、Godot＋GDScript 74/100。実コード・資料を参照した主観評価であり、エンジン実機・テスト実行は未確認。C#コアの型安全性・独立テスト、Godotの2D・テキスト資産・調整環境を評価。点差は実測上の優位を意味しない。
- 適性検証の参考案（旧ChatGPT提案・未承認、Claude側で再設計）：カード3枚・マナ・敵立ち絵、簡易ダメージ、斬撃・発光・振動・SE、Inspector調整、独立C#テスト、Claude Codeによる変更と再検証、Windowsビルドの別PC起動。M2/M4正式実装とは分離。エンジン/.NETバージョン、合格基準、JSON/Resource境界などは今後確定する。
- 未決：移行PoCの範囲と受入条件、コア分離、既存テスト・乱数再現、エディタでのカード／素材調整、Claudeの指示・Skills／CI・独立レビュー方式。Codex Skillsの正式ロードは未実証（旧[#22](https://github.com/elizabeeeth555/throne-of-succession/issues/22)）。実装状態の更新・承認境界を維持する。
- **引き継ぎ方針（2026-11-30・ユーザー合意）**：ChatGPTで運用しているAI駆動開発フロー、新規プロジェクトの入口、資料・仕様管理、権限・制約、再開・レビュー手順をClaude側で再現する。GitHubの共通テンプレートと王座固有資料を正本として、Claude／Claude Codeでの具体的な運用・入口・Skills・権限設定・不足機能の代替手順はClaude自身に設計させる。ChatGPT側ではGodot適性検証PoC等の詳細設計は進めない。先のPoC案は参考情報であり実装指示ではない。
- **運用移行の完了（2026-12-01）**：上記の運用再現は、共通テンプレート（ai-dev-template `2a23a13`）の導入として[#57](https://github.com/elizabeeeth555/throne-of-succession/issues/57)／[PR #58](https://github.com/elizabeeeth555/throne-of-succession/pull/58)でmainへ反映済み（BOOTSTRAPは後続でテンプレート`b837c45`に同期）。運用の正本はmainのWORKFLOW・PROJECT・AGENTS。本メモでは運用移行を検討対象から外す。
- **適性検証の進め方（2026-12-01・ユーザー合意・暫定）**：最初の適性検証は「最小構成でこれまで通りの開発作業（Issue→Claude Code実装→CI→独立レビュー→マージ）が回るか」の確認に絞る。演出・SE・エディタ調整などの手触りは後の段階に回す。M4は大規模変更のため、この確認を経てから慎重に導入する。具体的な範囲・合格基準・リポジトリ構成は未決。
- **リポジトリ構成（2026-12-01・ユーザー合意・暫定）**：現行の王座repo（elizabeeeth555/throne-of-succession）は旧Web版としてそのまま残し、Vercel・Supabase・計測の連携は変更しない。Godot開発版は新しいrepoに分離し、資料（SPEC・MEMO・ROADMAP・テンプレート類）をGit履歴ごとコピーして開始する。Issue・PRは移らないため、移行設計Issueは新repoで立て直して旧Issueへリンクする。新repoの名前、移す／移さない資料の線引き、旧repoの方針は下記で合意済み。新repoは2026-12-01に作成し（private）、旧repoのmain・`memo/engine-migration`・`memo/art-style`を履歴ごと投入済み。移行設計は新repoの[#1](https://github.com/elizabeeeth555/throne-of-succession-game/issues/1)で継続する（旧[#55](https://github.com/elizabeeeth555/throne-of-succession/issues/55)は移管）。
- **分離の詳細（2026-12-01・ユーザー合意・暫定）**：新repo名は`throne-of-succession-game`（エンジン名を含めない）。旧repoは改名しない。新repoに残す：AGENTS／CLAUDE・`.agents`・`.claude`・Issue／PRテンプレート、WORKFLOW・CODING_STANDARDS・BOOTSTRAP・README、SPEC・ROADMAP・MEMO、PROJECT（技術構成・Vercel例外・`npm run check`をGodot版向けに書き直す）、`docs/mockups/m4`。新repoから外す（旧repoと履歴に残る）：`src/`・`index.html`・`package*`・vite／ts／eslint設定・`supabase/`・`check.yml`（.NET用CIへ置換）・`docs/features/play-telemetry.md`（旧repoへのリンクのみ残す）。M2戦闘コアの移植元TSは旧repoを参照する。旧repoは凍結し、セキュリティ修正と致命的バグ修正のみ行う。
- **適性検証PoCの範囲（2026-12-01・ユーザー合意・暫定）**：確かめるのは「Godotでこれまで通りのAI駆動開発が回るか」だけ。作るもの：戦闘ルールのごく一部（マナを引く・カード1枚でダメージ程度）とそのテスト、画面1枚（引いたマナとHP表示、カード1枚使用）。合格基準：(1)Claude CodeがGodotエディタを触らずにコード変更とテストを完結できる、(2)PRでCIが自動実行される、(3)レビュー担当がPR差分とCIだけで判断できる、(4)ユーザーのWindowsでGodotエディタから開いて動く。通れば正式採用をユーザーが判断し、つまずけば原因を見て修正か他候補（Unity＋C#等）との比較に戻る。対象外：演出・SE・手触り、M2移植、M4実装、配布、計測。
- 技術詳細の推奨案（Claude提案・未承認、PoC Issue作成時に確定）：Godotは着手時点の最新安定版（現時点は4.7系、4.8安定版が出ていれば4.8）をIssueで固定。.NETは10（LTS）で統一（4.7との組み合わせは未検証で、PoCの最初に確認）。構成は`core/`（Godot非依存の純C#）・`core.Tests/`（xUnit）・`game/`（Godotプロジェクト、coreを参照し画面と入力のみ）。CIは最初は`dotnet build`／`dotnet test`のみでGodot本体を入れない。
- **適性検証の結果とエンジン正式採用（2026-12-01・ユーザー決定）**：[#4](https://github.com/elizabeeeth555/throne-of-succession-game/issues/4)／[PR #5](https://github.com/elizabeeeth555/throne-of-succession-game/pull/5)で合格基準4項目をすべて達成（結果は#4のコメント）。これを受けて**Godot＋C#を正式採用**する（Godot 4.7.2 .NET版・.NET 10、構成は`core/`・`core.Tests/`・`game/`）。見つかった課題：WindowsのGodotエディタで開くとC#のインデントがタブ化・改行コード差分が出る（対策は別Issue）。
- **M2部分移植の進め方（2026-12-02・ユーザー合意・暫定）**：移すのはM1/M2とM4のSPECで同じルールの部分だけ（マナ袋の抽選・補充、マナプールの保存・失効、支払い、ターン進行、ダメージ・防御、勝敗など。範囲は突き合わせ一覧で確定）。M2とM4で違うルール（特殊マナ・袋改変・カード数値など）はM2版を移さずM4のSPECで作る。M2固有（カード交換・3戦の簡易継承・3流派の全カード・画面）は対象外。正しさは旧TS版テストの該当シナリオをxUnitに移し、乱数を固定して確かめる。検証用M2カードはテスト側だけに置き、`core`本体（M4の実行経路）からは参照できないようにする。画面は作らない。ボスAI（合法手探索）は2段目以降。
- 次：相談AIがM1/M2とM4のSPECを突き合わせ「同じ／違う」一覧を作り、ユーザーが範囲を確定してから移植Issueを作る。

### M-036 M4第1段階の残る仕様境界
- 採用済み仕様は[SPECのM4節](SPEC.md)、承認・過去案の詳細は[設計MEMO固定版](https://github.com/elizabeeeth555/throne-of-succession/blob/eec4bc57a1ef4f4f105e5d4bd08ff8d72ec2acaa/docs/MEMO.md)を参照。旧案を自動採用しない。過去のメモ・モック制作履歴はGitのコミット履歴から参照する。
- 未決（該当実装Issueの確定前に解消）：M4-CARD-002 調律＋の特殊色指定可否、色内個体・空袋・敵順列の扱い。M4-BAT-004／INS-001 同名待機の個別使用合法性、彩換未使用時の消費、点火・還流の対象競合、貫通・反照・鏡界・天尽・司祭の割込み解決順。M4-REWARD-001／SHOP-001／INS-002 候補枯渇時の代替抽選順、空在庫の補充条件、刻印カテゴリ不足。これらは採用済みの基本原則を維持し、ゲーム結果が変わる判断はユーザー確認する。
- 補完案（未承認）：調律＋は赤青黄・白を選択可能、爆弾除外、同色はランダム、敵側は該当色先頭を取り出す。候補不足は同レアリティ優先後に別レアリティ、購入可能商品を全購入した場合補充、候補ゼロ操作は無効。刻印は合法候補で補完。上記は実装指示ではない。
- 技術詳細：安定スロットIDと戦闘個体、保存破損・バージョン差、編成確定保存、プレイ時間、王門からの王情報入口、設定項目、表示寸法。実装設計で既承認の挙動を変えず具体化。現行M2の同意・計測仕様を保護し、M4計測の対象と送信方式は別途決める。
- 次：関連実装Issueの前に重要な細則のみ決定し、確定仕様の40桁SHA・対象ID・受入条件を固定する。未決を推測で実装しない。数値・経済・難易度・先攻有利・攻撃優先AIの影響は試遊とシミュレーションで確認（旧M1試遊[#18](https://github.com/elizabeeeth555/throne-of-succession/issues/18)、M2設計[#42](https://github.com/elizabeeeth555/throne-of-succession/issues/42)の残検証を後続へ移す。旧受入条件を全達成したという意味ではない）。

### M-012 試遊配信・自動ログ収集

- **合意済み配布要件（2026-11-30）**：検証段階で知人への配布が容易であれば、Webビルド・URL試遊は必須ではない。Web配信も候補として残す。PCネイティブビルドのZIP限定共有は候補（未採用）。対応OS・配布方法・署名／警告・更新手順・ログ送信の検証は未決。既存Web版・計測契約は保護し、新規公開や設定変更は別承認。GitHub Pages一般公開（旧M-009）は未承認。
- 現行の正本は[計測仕様](features/play-telemetry.md)。TEL-002 v0.6の設計は[#20](https://github.com/elizabeeeth555/throne-of-succession/issues/20)、コードは[PR #28](https://github.com/elizabeeeth555/throne-of-succession/pull/28)でmain反映済みだが、仕様上の実装状態は未実装のまま。Supabase実環境・競合・停止／削除後の再送防止・Cron・iPhone Safari等の全受入達成は未確認。収集実績のみで合格にしない。
- 次：移行PoCで選定した試遊配布方式、ログ収集と既存同意／権限／保存契約を検証する計画を立てる。M4ログの追加項目、旧ログとの互換性、配信方式は未決。既存環境・履歴・データを保護し、変更／公開は別承認。

### M-035 世代継承・将来のゲーム拡張

- 方針：M4第2段階で前ランの構築を次代の王に反映。デッキ・控え・刻印・袋・強化・HP補正・AI・周回回数・保存の範囲は未決。第1段階に追加しない。
- 将来候補（未採用）：4色目・袋12個・抽選4個・デッキ7枚への段階的拡張、初期スキルのランダム化、リバーシブルカード、変則マナ強化、抽選順固定、色変換／2色化／白黒マナ、レア確定イベント、王冠マナ／王の権能、恒久成長、追加敵・イベント。英雄の未来順公開は後日比較する案。
- 追加カード候補：破陣（旧M-015）、精密調律（再使用等、効果・コスト未決）。M-014のプール干渉旧案、M-002の行動意図予告は歴史的な検討案で、現行M4に自動追加しない。
- 次：単独1ランの試遊後、継承設計と必要な拡張を選択する。旧構想は下記固定履歴から追跡する。

### M-019 世界観・アート・キャラクター

- 案：旧世界観の災厄・封印・老王等と、世界＝絵札、王＝王札、褪色＝色が抜ける崩壊という新構想の整理が未決。暗め・低彩度のトランプ／ステンドグラス調、王札の上下に現王と敗れた前王を配する案。最終採用範囲は未確定。
- **承認済みのM4素材方針**：各流派男女1人ずつの6人物、英雄版6枚＋対応する王版6枚＝12立ち絵を基本構想とする。英雄と王の立ち絵は別々とし、王は年月を経た姿。素材制作時期・具体的表現は未決で、初回試遊は仮素材で可。第1段階に王化・世代継承を追加するものではない。英雄の性能・初期構成は SPEC の M4-RUN-001 を参照する。
- **将来の方向性・未決の実現方法**：製品版の人物数をM4の6人に固定せず、複数素体・色・装飾・装備等の差分でランごとの個体差を表現し、ラン中の構築やイベントによる外見変化も検討する。素体数・差分パーツ・変化／継承ルール・実装方式は未確定。初期スキルのランダム化は未採用の将来候補。これらをM4第1段階の実装対象へ自動追加しない。
- 次：M4試遊後に本格素材・演出・世界観を具体化。旧版を無条件移植しない。[旧世界観の固定資料](https://github.com/elizabeeeth555/throne-of-succession/blob/e62440e34a83b04de2c4d2345c1babbc94e981ca/docs/SPEC.md)。

## 過去の検討履歴（現行仕様ではない）

- [旧固定Inbox・MEMO](https://github.com/elizabeeeth555/throne-of-succession/blob/21f4eb88090e7a91be7dee011079f2420235f572/docs/MEMO.md)
- [M2カード設計・比較](https://github.com/elizabeeeth555/throne-of-succession/blob/f55c7a5eaa606fadb50995818ec480bdfd5e1457/docs/MEMO.md)
- [M2構築への引き継ぎ・将来構想](https://github.com/elizabeeeth555/throne-of-succession/blob/d69793568b2e5c0e319ae9b4a1b03505995bbb5e/docs/MEMO.md)
- [M4設計・採用履歴](https://github.com/elizabeeeth555/throne-of-succession/blob/eec4bc57a1ef4f4f105e5d4bd08ff8d72ec2acaa/docs/MEMO.md)

各履歴の未採用案や古い数値を実装指示として使わない。旧ブランチの削除は履歴を継続参照できる保護手段を確認してから別承認で行う。
