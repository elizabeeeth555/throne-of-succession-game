#!/usr/bin/env bash
# tools/godot-version で固定したGodotを取得し、SHA512を検証して展開する。
# 使い方: tools/install_godot.sh [展開先ディレクトリ]   （既定: $RUNNER_TEMP または /tmp 配下）
# 成功すると実行ファイルの絶対パスを標準出力の最終行に出す。
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
source "$TOOLS_DIR/godot-version"

dest="${1:-${RUNNER_TEMP:-/tmp}/godot-$GODOT_VERSION}"
mkdir -p "$dest"
zip="$dest/$GODOT_ZIP"
if [ ! -f "$zip" ]; then
  curl -fsSL --retry 3 -o "$zip" "$GODOT_URL"
fi
echo "$GODOT_SHA512  $zip" | sha512sum -c - >&2
unzip -q -o "$zip" -d "$dest"
chmod +x "$dest/$GODOT_BIN_REL"
echo "$dest/$GODOT_BIN_REL"
