# tools/*.sh 共通：Godot実行ファイルの解決。source して使う。
TOOLS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$TOOLS_DIR/.." && pwd)"

resolve_godot() {
  if [ -n "${GODOT:-}" ]; then
    echo "$GODOT"
  elif command -v godot >/dev/null 2>&1; then
    command -v godot
  else
    echo "Godotが見つからない。環境変数 GODOT に実行ファイルを指定するか、tools/install_godot.sh を使う。" >&2
    return 1
  fi
}
