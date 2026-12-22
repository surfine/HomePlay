#!/usr/bin/env python3
"""Claude Code hook: before a turn ends, nudge once if Swift or tooling files
changed in this session after the last passing `zsh tooling/ci.sh`.

  SessionStart -> ci_gate.py start   (records when this session began)
  Stop         -> ci_gate.py stop    (blocks once with a reason, never loops)

ci.sh touches .build/ci-last-pass when every step passes.
"""
import json
import pathlib
import subprocess
import sys
import time

root = pathlib.Path(__file__).resolve().parents[2]
data = json.load(sys.stdin)
sessions = root / ".build" / "agent-sessions"
sessions.mkdir(parents=True, exist_ok=True)
start = sessions / f"{data.get('session_id', 'unknown')}.start"

if sys.argv[1:] == ["start"]:
    start.touch()
    week_ago = time.time() - 7 * 86400
    for old in sessions.glob("*.start"):
        if old.stat().st_mtime < week_ago:
            old.unlink(missing_ok=True)
    sys.exit(0)

if data.get("stop_hook_active") or not start.exists():
    sys.exit(0)

marks = [p.stat().st_mtime for p in (start, root / ".build" / "ci-last-pass") if p.exists()]
threshold = max(marks)
status = subprocess.run(
    ["git", "status", "--porcelain", "--", "Sources", "Package.swift", "Package.resolved", "tooling"],
    cwd=root, capture_output=True, text=True,
).stdout
paths = [line[3:].split(" -> ")[-1].strip('"') for line in status.splitlines() if len(line) > 3]
changed = [p for p in paths if (root / p).is_file() and (root / p).stat().st_mtime > threshold]
if changed:
    shown = ", ".join(changed[:5]) + (" …" if len(changed) > 5 else "")
    print(json.dumps({
        "decision": "block",
        "reason": f"Files changed this session after the last passing `zsh tooling/ci.sh`: {shown}. "
                  "Run it before saying the build works, or state plainly that the build is unverified.",
    }))
