# 素材の置き場所

立ち絵・カード絵・効果音・曲は、この下の種類ごとのフォルダに置く（`portraits/`・`cards/`・`se/`・`bgm/`）。

UIの図像（流派の紋章 `ui/emblems/power.svg`・`guard.svg`・`technique.svg` など）は `ui/` に置き、シーン（`.tscn`）から直接参照する。差し替えは同じ名前で上書きするか、エディタでボタンの `icon` を付け替える。流派の紋章は中立色で描き、マナの色（赤青黄）を使わない。

差し替えは次の2つだけで済む。

1. ファイルをここに置く（同じ名前で上書きしてもよい）
2. `Media/asset_library.gd` の対応づけ（ID → `res://assets/...` のパス）に1行足す

IDの作り方は `Media/asset_ids.gd`（例：`portrait.soot_blade_sentry`・`card.basic_attack`・`se.card_played`）。
対応づけのない素材・読み込めない素材は、仮の表示（色の四角・無音）で動く。
