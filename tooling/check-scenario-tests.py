#!/usr/bin/env python3
"""iAP2、H.264、Wire 的改動要在同一個變更裡附上離線情境測試。

這些路徑平常只能靠實車驗證，所以每次改動都要同時改對應的離線測試：
  Sources/IAP2           → Sources/iap2-offline-tests
  Sources/H264、Sources/Wire → Sources/session-tests
確實不需要新測試（純註解、重新命名）時，在任一 commit 訊息加一行
`Scenario-tests: none (原因)`。

用法：
  check-scenario-tests.py --base <ref>   比對 <ref>...HEAD（CI 的 PR 檢查）
  check-scenario-tests.py --staged        比對暫存區（本機 commit 前）
  check-scenario-tests.py --hook          Claude Code PreToolUse hook：讀 stdin，
                                          只處理 git commit，違規時拒絕
"""
import json
import re
import subprocess
import sys

RULES = [
    (("Sources/IAP2/",), "Sources/iap2-offline-tests/"),
    (("Sources/H264/", "Sources/Wire/"), "Sources/session-tests/"),
]
WAIVER = re.compile(r"^Scenario-tests:\s*none\b", re.M)


def git(*args):
    return subprocess.run(["git", *args], capture_output=True, text=True, check=True).stdout


def missing(files):
    problems = []
    for sources, tests in RULES:
        touched = [f for f in files if f.startswith(sources)]
        if touched and not any(f.startswith(tests) for f in files):
            problems.append(f"改了 {', '.join(sorted(touched)[:3])}，但沒有改 {tests}")
    return problems


def report(problems):
    return ("iAP2／H.264／Wire 的改動要附離線情境測試，因為這些路徑平常只能靠實車驗證：\n  "
            + "\n  ".join(problems)
            + "\n確實不需要新測試時，在 commit 訊息加一行 `Scenario-tests: none (原因)`。")


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "--staged"
    if mode == "--base":
        base = sys.argv[2]
        files = git("diff", "--name-only", f"{base}...HEAD").split()
        if WAIVER.search(git("log", "--format=%B", f"{base}..HEAD")):
            return 0
        problems = missing(files)
        if problems:
            print(report(problems), file=sys.stderr)
            return 1
        return 0
    if mode == "--staged":
        problems = missing(git("diff", "--cached", "--name-only").split())
        if problems:
            print(report(problems), file=sys.stderr)
            return 1
        return 0
    if mode == "--hook":
        data = json.load(sys.stdin)
        command = data.get("tool_input", {}).get("command", "")
        if not re.search(r"\bgit\b[^|;&]*\bcommit\b", command) or WAIVER.search(command):
            return 0
        files = git("diff", "--cached", "--name-only").split()
        if re.search(r"\bcommit\b[^|;&]*\s-[a-zA-Z]*a", command):
            files += git("diff", "--name-only").split()
        problems = missing(files)
        if problems:
            print(json.dumps({"hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "deny",
                "permissionDecisionReason": report(problems),
            }}, ensure_ascii=False))
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
