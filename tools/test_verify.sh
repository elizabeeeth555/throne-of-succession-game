#!/usr/bin/env bash
# 検証層自体のテスト（偽陽性対策）。正常fixtureは合格し、壊したfixtureは必ず失敗することを確認する。
# 使い方: tools/test_verify.sh
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
resolve_godot >/dev/null || exit 2
status=0

expect() { # expect pass|fail <fixture名>
  local want="$1" name="$2"
  if "$TOOLS_DIR/verify_load.sh" "$TOOLS_DIR/fixtures/$name" >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [ "$got" = "$want" ]; then
    echo "OK   $name: 期待どおり $want"
  else
    echo "NG   $name: 期待 $want、実際 $got"
    status=1
  fi
}

expect pass ok
expect fail broken_syntax
expect fail broken_missing_resource
expect fail broken_script_error
exit $status
