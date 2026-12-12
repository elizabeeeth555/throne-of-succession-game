#!/usr/bin/env bash
# Godotプロジェクト内の全 .tscn が読み込める（load→instantiate→add_child）ことを検証する。
# 使い方: tools/verify_load.sh [プロジェクトdir（既定: game）]
# 失敗条件: verify_load.gd の失敗（終了コード≠0）、または出力に ERROR: / SCRIPT ERROR: が1行でもある。
# 環境変数 GODOT でGodot実行ファイルを指定できる（無ければPATHの godot）。
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GODOT_BIN="$(resolve_godot)" || exit 2
project="${1:-$REPO_ROOT/game}"
project="$(cd "$project" && pwd)"
log="$(mktemp)"
trap 'rm -f "$log"' EXIT

# 初回のインポート（.godot/ の生成）。ここのエラーは検証対象ではないので出力だけ見せる。
"$GODOT_BIN" --headless --path "$project" --import >"$log" 2>&1 || true
# C#のあるプロジェクトは、先に dotnet build が済んでいること（game/ は CI・手順で実施）。

"$GODOT_BIN" --headless --path "$project" -s "$TOOLS_DIR/godot/verify_load.gd" 2>&1 | tee "$log"
code=${PIPESTATUS[0]}

fail=0
if [ "$code" -ne 0 ]; then
  echo "verify_load: 検証スクリプトが失敗した（終了コード $code）" >&2
  fail=1
fi
if grep -E '^(ERROR|SCRIPT ERROR):' "$log" >/dev/null; then
  echo "verify_load: 出力に ERROR / SCRIPT ERROR がある" >&2
  fail=1
fi
exit $fail
