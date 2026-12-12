#!/usr/bin/env bash
# 指定シーンを仮想ディスプレイ（Xvfb）で起動し、PNGを保存する。ゲートではなく目視確認用。
# 使い方: tools/capture.sh <res://シーンパス> <出力PNG> [プロジェクトdir（既定: game）]
# 例: tools/capture.sh res://Screens/TitleScreen.tscn /tmp/title.png
# 解像度は既定1400x900x24の画面上で、プロジェクト設定のビューポート（1366x768）で撮影される。
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GODOT_BIN="$(resolve_godot)"
scene="${1:?シーンパス（res://...）を指定}"
out="$(realpath -m "${2:?出力PNGを指定}")"
project="$(cd "${3:-$REPO_ROOT/game}" && pwd)"
mkdir -p "$(dirname "$out")"

"$GODOT_BIN" --headless --path "$project" --import >/dev/null 2>&1 || true
xvfb-run -a -s "-screen 0 1400x900x24" \
  "$GODOT_BIN" --path "$project" --rendering-driver opengl3 \
  -s "$TOOLS_DIR/godot/capture_screenshot.gd" -- "$scene" "$out"
test -s "$out"
