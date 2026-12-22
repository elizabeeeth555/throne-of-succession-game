#!/usr/bin/env bash
# tools/godot-version で固定したGodotに対応する標準版エクスポートテンプレートを取得し、SHA512を検証して配置する。
# 使い方: tools/install_export_templates.sh [作業ディレクトリ]   （既定: $RUNNER_TEMP または /tmp 配下）
# 配置先: ${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/<版>/ （例: 4.7.2.stable）
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
source "$TOOLS_DIR/godot-version"

# 公式 SHA512-SUMS.txt（godot-builds 4.7.2-stable）の Godot_v4.7.2-stable_export_templates.tpz の値。
# godot-version の版を上げたら、この値も更新する（版が合わなければ失敗する）。
TEMPLATES_VERSION=4.7.2-stable
TEMPLATES_SHA512=ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079

if [ "$GODOT_VERSION" != "$TEMPLATES_VERSION" ]; then
  echo "godot-version ($GODOT_VERSION) とテンプレートのハッシュ ($TEMPLATES_VERSION) の版が違う。TEMPLATES_* を更新すること" >&2
  exit 1
fi

work="${1:-${RUNNER_TEMP:-/tmp}/godot-templates-$GODOT_VERSION}"
mkdir -p "$work"
tpz="$work/Godot_v${GODOT_VERSION}_export_templates.tpz"
if [ ! -f "$tpz" ]; then
  curl -fsSL --retry 3 -o "$tpz" "https://github.com/godotengine/godot-builds/releases/download/$GODOT_VERSION/Godot_v${GODOT_VERSION}_export_templates.tpz"
fi
echo "$TEMPLATES_SHA512  $tpz" | sha512sum -c - >&2

dest="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_VERSION/-/.}"
mkdir -p "$dest"
unzip -q -o "$tpz" -d "$work/extracted"
cp -f "$work"/extracted/templates/* "$dest/"
echo "$dest"
