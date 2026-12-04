#!/usr/bin/env python3
"""guard.py の判定テスト（標準ライブラリのみ）。実行：python3 .claude/hooks/test_guard.py"""
import importlib.util, json, os, subprocess, sys, unittest
sys.dont_write_bytecode = True  # テスト実行で __pycache__ を作らない

HERE = os.path.dirname(os.path.abspath(__file__))
GUARD = os.path.join(HERE, "guard.py")
_spec = importlib.util.spec_from_file_location("guard", GUARD)
guard = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(guard)

ASK, DENY, PASS = "ask", "deny", None

# 既存の判定（前回の確認パターン）
BASE = [
    ("git push origin main", ASK),
    ("git push -u origin main", ASK),
    ("git push origin master", ASK),
    ("git push origin HEAD:main", ASK),
    ("git push origin feature:main", ASK),
    ("git push origin HEAD:refs/heads/main", ASK),
    ("git push origin refs/heads/main", ASK),
    ("git -C /path/to/repo push origin main", ASK),
    ("git push --force origin main", DENY),
    ("git push -f origin main", DENY),
    ("git push --force-with-lease origin main", DENY),
    ("git push origin +main", DENY),
    ("git push origin +HEAD:main", DENY),
    ("git -C repo push -f origin main", DENY),
    ("git push origin --delete feature", DENY),
    ("git push origin -d feature", DENY),
    ("git push origin :feature", DENY),
    ("git push origin feature", PASS),
    ("git push -u origin docs/claude-code-support", PASS),
    ("git push --force origin feature", PASS),
    ("git push origin main-notes", PASS),
    ("git push", PASS),
    ("git status", PASS),
    ("git checkout main", PASS),
    ("git log origin/main", PASS),
    ("gh api -X DELETE repos/o/r/git/refs/heads/feature", DENY),
    ("gh api --method=DELETE repos/o/r/git/refs/heads/feature", DENY),
    ("gh api --method DELETE repos/o/r/git/refs/heads/feature", DENY),
    ("gh api -X PUT repos/o/r/pulls/7/merge", ASK),
    ("gh api -X POST repos/o/r/merges -f base=main -f head=feature", ASK),
    ("gh api -X PATCH repos/o/r/git/refs/heads/main -f sha=abc", ASK),
    ("gh api -X PUT repos/o/r/contents/a.md?branch=main", ASK),
    ("gh api repos/o/r/pulls/7", PASS),
    ("gh api repos/o/r/git/refs/heads/main", PASS),  # 読み取り（GET）は通す
    ("gh api --method GET repos/o/r/git/refs/heads/main", PASS),
    ("gh api repos/o/r/pulls/7/merge", PASS),  # マージ済みかの確認（GET）
    ("gh api repos/o/r/contents/a.md?ref=main", PASS),
    ("gh api repos/o/r/pulls/7/merge -X PUT -f sha=abc", ASK),
    ("gh api repos/o/r/git/refs/heads/main -f sha=abc", ASK),  # メソッド省略でも本文ありは書き込み
    ("gh api repos/o/r/contents/a.md -f branch=main -f message=x -f content=eA==", ASK),
    ("gh pr merge 7", ASK),
    ("git fetch origin main && git push origin feature", PASS),
    ("git add . && git commit -m x && git push origin main", ASK),
    ("git push origin feature; git push -f origin main", DENY),
]

# 今回の追加分
NEW = [
    ('git push origin "main"', ASK),
    ("git push origin 'main'", ASK),
    ('git push -f origin "main"', DENY),
    ('git push origin "HEAD:main"', ASK),
    ("git push --mirror", DENY),
    ("git push --mirror origin", DENY),
    ("git push --all", ASK),
    ("git push --all origin", ASK),
    ("git push --all --force origin", DENY),
    ("gh api -X PATCH repos/o/r/git/refs/heads/main -f sha=abc -F force=true", DENY),
    ("gh api -X PATCH repos/o/r/git/refs/heads/main -f force=true", DENY),
    ("""curl -X PATCH https://api.github.com/repos/o/r/git/refs/heads/main -d '{"sha":"x","force":true}'""", DENY),
    ("gh api -X PATCH repos/o/r/git/refs/heads/feature -F force=true", PASS),
    # 調査Bで塞いだもの
    ("git push -uf origin main", DENY),
    ("git push --prune origin", DENY),
    ("git push origin 'refs/heads/*:refs/heads/*'", ASK),
    ("git -c core.x=y push origin main", ASK),
    ("git --no-pager push origin main", ASK),
    ("git send-pack origin main", ASK),
    ('sh -c "git push origin main"', ASK),
    ("""python3 -c "import subprocess; subprocess.run(['git','push','origin','main'])" """, ASK),
    ("""python3 -c "subprocess.run(['git','push','origin',':feature'])" """, DENY),
    ("git push origin $(echo main)", ASK),
    ("curl -X DELETE -H x https://api.github.com/repos/o/r/git/refs/heads/feature", DENY),
    ("curl -X PUT https://api.github.com/repos/o/r/pulls/7/merge", ASK),
    ("gh api -X PUT repos/o/r/contents/a.md -f message=x -f content=eA==", ASK),
    ("gh api -X PUT repos/o/r/contents/a.md -f branch=feature -f message=x", PASS),
    ("gh api -X PUT repos/o/r/pulls/7/ccr/auto_merge -f merge_method=squash", ASK),
    ("gh api graphql -f query='mutation{deleteRef(input:{refId:x}){clientMutationId}}'", DENY),
    ("gh api graphql -f query='mutation{mergePullRequest(input:{pullRequestId:x}){clientMutationId}}'", ASK),
    ("gh api graphql -f query='{viewer{login}}'", PASS),
    ("gh pr merge 7 --squash --delete-branch", ASK),
    ("gh repo sync", ASK),
    ("gh repo sync --force", DENY),
    # 誤検知しないこと
    ("git commit -m 'mainを更新する'", PASS),
    ("git commit -m 'docs: update main page'", PASS),
    ("git push origin feature --dry-run", PASS),
    ("git push origin feature/x", PASS),
    ("echo main", PASS),
]


class TestDecide(unittest.TestCase):
    def check(self, cases):
        for cmd, want in cases:
            with self.subTest(cmd=cmd):
                self.assertEqual(guard.decide(cmd)[0], want)

    def test_base(self):
        self.check(BASE)

    def test_new(self):
        self.check(NEW)


class TestHookIO(unittest.TestCase):
    def run_hook(self, stdin):
        return subprocess.run([sys.executable, GUARD], input=stdin, capture_output=True, text=True)

    def test_deny_output(self):
        p = self.run_hook(json.dumps({"tool_input": {"command": "git push -f origin main"}}))
        out = json.loads(p.stdout)["hookSpecificOutput"]
        self.assertEqual((out["hookEventName"], out["permissionDecision"]), ("PreToolUse", "deny"))

    def test_pass_is_silent(self):
        p = self.run_hook(json.dumps({"tool_input": {"command": "git status"}}))
        self.assertEqual((p.returncode, p.stdout), (0, ""))

    def test_broken_input_fails_open(self):
        p = self.run_hook("not json")
        self.assertEqual((p.returncode, p.stdout), (0, ""))


if __name__ == "__main__":
    print(f"cases: base={len(BASE)} new={len(NEW)}")
    unittest.main(verbosity=1)
