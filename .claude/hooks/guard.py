#!/usr/bin/env python3
"""PreToolUse(Bash) guard. 方針A: mainへ入れる操作=ask / mainへのforce push・リモートブランチ削除=deny / 他は素通り。
軽量な誤操作防止であり、完全なシェル解析はしない。未知の書き方は見落としうる。既知の漏れはここに1行で追記する。
- スクリプトが壊れる・python3が無い（Windows等）と素通りになる（fail-open）。
- mainをチェックアウトした状態での引数なし `git push`・`git push origin HEAD` は文字列から判定できない。
- gitのエイリアス・設定（remote.*.push等）・環境変数・変数展開・スクリプトファイル経由・MCPのGitHubツールは対象外。
- デフォルトブランチ名は main／master だけを想定。
テストは同じフォルダの test_guard.py（`python3 .claude/hooks/test_guard.py`）。"""
import json, re, sys

# 区切り：空白・:・+・/、Python等のリスト表記の , [ ( と、$( ) の閉じ括弧
MAIN = r"(?:^|[\s:+/,\[(])(?:refs/heads/)?(?:main|master)(?=[\s,\])]|$)"
# `git push`・`git -C dir push`・`git -c k=v push`・['git','push'] 等。send-pack も同じ扱い
GIT_PUSH = r"\bgit\b(?:[\s,]+-[cC][\s,]+[^\s,]+|[\s,]+--?[\w-]+(?:=[^\s,]+)?)*[\s,]+(?:push|send-pack)\b"
FORCE = r"(--force\b|--force-with-lease|\s-[a-zA-Z]*f\b|[\s,]\+\S)"
API = r"\bgh\s+api\b|\bcurl\b.*api\.github\.com"


def decide_push(c):
    force = re.search(FORCE, c)
    if re.search(r"--mirror\b", c):
        return "deny", "--mirrorはmainの上書き・リモートブランチ削除を含むため禁止"
    if re.search(r"--prune\b", c):
        return "deny", "--pruneはリモートブランチを削除するため禁止"
    if force and (re.search(MAIN, c) or re.search(r"--all\b|\*", c)):
        return "deny", "mainへのforce pushは禁止"
    if re.search(r"(--delete\b|\s-[a-zA-Z]*d\b|[\s,]:\S)", c):
        return "deny", "リモートブランチの削除は禁止"
    if re.search(r"--all\b", c) or re.search(r"\S\*", c):
        return "ask", "全ブランチのpush（mainを含む）"
    if re.search(MAIN, c):
        return "ask", "mainへの直接push（マージと同じ扱い）"
    return None, ""


def is_write(c):
    """HTTPメソッドを推定する。明示がGET以外、または明示なしで本文（-f/-F/--input/-d等）を送るなら書き込み。"""
    m = re.search(r"(?:-X\s*|--method[=\s]\s*|--request[=\s]\s*)([A-Za-z]+)", c)
    if m:
        return m.group(1).upper() != "GET"
    return bool(re.search(r"(?:^|\s)(?:-f|-F|--field|--raw-field|--input|-d|--data(?:-raw|-binary)?)(?=[\s=]|$)", c))


def decide_api(c):
    if re.search(r"(-X\s*|--method[=\s]\s*|--request[=\s]\s*)DELETE\b", c, re.I) and "git/refs" in c:
        return "deny", "リモートブランチの削除は禁止"
    main_ref = re.search(r"git/refs/heads/(main|master)\b", c)
    if main_ref and re.search(r"\bforce[=:]\s*true\b", c, re.I):
        return "deny", "REST経由のmain強制更新は禁止"
    write = is_write(c)
    if write and (re.search(r"pulls/\d+/merge\b", c) or re.search(r"repos/[^/\s]+/[^/\s]+/merges\b", c) or "auto_merge" in c):
        return "ask", "PRのマージ／mainへのREST経由マージ"
    if write and (main_ref or re.search(r"contents/.*branch=(main|master)\b", c)):
        return "ask", "REST経由のmain書き込み（マージと同じ扱い）"
    if (re.search(r"contents/", c) and re.search(r"(-X\s*|--method[=\s]\s*|--request[=\s]\s*)(PUT|DELETE)\b", c, re.I)
            and not re.search(r"branch=", c)):
        return "ask", "branch指定なしのcontents書き込み（デフォルトブランチ＝mainに入る）"
    if "graphql" in c:
        if re.search(r"\bdeleteRef\b", c):
            return "deny", "リモートブランチの削除は禁止"
        if re.search(r"\b(mergePullRequest|enablePullRequestAutoMerge|mergeBranch|updateRefs?)\b", c):
            return "ask", "GraphQL経由のマージ／ref更新"
    return None, ""


def decide_one(c):
    c = c.replace('"', "").replace("'", "")  # 引用符付きの "main" 等を素の語として扱う
    if re.search(GIT_PUSH, c):
        return decide_push(c)
    if re.search(API, c):
        return decide_api(c)
    if re.search(r"\bgh\s+pr\s+merge\b", c):
        return "ask", "PRのマージ" + ("（ブランチ削除付き）" if re.search(r"--delete-branch|\s-d\b", c) else "")
    if re.search(r"\bgh\s+repo\s+sync\b", c):
        if re.search(r"--force\b", c):
            return "deny", "gh repo sync --forceはmainを強制上書きしうるため禁止"
        return "ask", "gh repo syncはmainへ書き込む"
    return None, ""


def decide(cmd):
    result = (None, "")
    for seg in re.split(r"&&|\|\||[;|\n]", cmd):  # 連結されたコマンドは1つずつ判定
        d, why = decide_one(" ".join(seg.split()))
        if d == "deny":
            return d, why
        if d == "ask":
            result = (d, why)
    return result


def main():
    try:
        d, why = decide((json.load(sys.stdin).get("tool_input") or {}).get("command", ""))
    except Exception:
        sys.exit(0)  # fail-open（既知。冒頭に記録）
    if d:
        print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse",
                                                 "permissionDecision": d, "permissionDecisionReason": why}}))


if __name__ == "__main__":
    main()
