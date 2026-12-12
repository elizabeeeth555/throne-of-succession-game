#!/usr/bin/env bash
# GDScriptのテスト（GUT）をGodot headlessで実行する。
# 使い方: tools/test_gut.sh [プロジェクトdir（既定: game）] [GUTへの追加引数…]
# 失敗条件: テスト失敗（GUTが非ゼロ終了）、またはテストが1件も実行されなかった、または出力に SCRIPT ERROR: がある。
# 環境変数 GODOT でGodot実行ファイルを指定できる（無ければPATHの godot）。
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GODOT_BIN="$(resolve_godot)" || exit 2
project="${1:-$REPO_ROOT/game}"
project="$(cd "$project" && pwd)"
shift $(( $# > 0 ? 1 : 0 ))
log="$(mktemp)"
trap 'rm -f "$log"' EXIT

# class_name のキャッシュ（.godot/）を作る。GUTがテストを見つけるのに要る
"$GODOT_BIN" --headless --path "$project" --import >"$log" 2>&1 || true

"$GODOT_BIN" --headless --path "$project" -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json "$@" 2>&1 | tee "$log"
code=${PIPESTATUS[0]}

fail=0
if [ "$code" -ne 0 ]; then
  echo "test_gut: GUTが失敗した（終了コード $code）" >&2
  fail=1
fi
# 0件実行（テストが見つからない）を成功にしない
if ! grep -E '^Tests +[1-9][0-9]*' "$log" >/dev/null; then
  echo "test_gut: 実行されたテストが0件" >&2
  fail=1
fi
if grep -E '^SCRIPT ERROR:' "$log" >/dev/null; then
  echo "test_gut: 出力に SCRIPT ERROR がある" >&2
  fail=1
fi
exit $fail
