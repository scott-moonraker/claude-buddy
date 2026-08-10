#!/usr/bin/env python3
"""Claude Code hook -> buddy session-state file.
Usage: hook.py <working|stopped|waiting|end>   (hook JSON on stdin)"""
import sys, json, os, pathlib

# the buddy's own headless claude calls must not register as sessions
if os.environ.get("CLAUDE_BUDDY_SELF"):
    sys.exit(0)

try:
    data = json.load(sys.stdin)
except Exception:
    data = {}
sid = str(data.get("session_id", "unknown"))[:64].replace("/", "_")
state = sys.argv[1] if len(sys.argv) > 1 else "unknown"

d = pathlib.Path.home() / ".claudebuddy" / "sessions"
d.mkdir(parents=True, exist_ok=True)
f = d / sid
try:
    if state == "end":
        f.unlink(missing_ok=True)
    else:
        f.write_text(state)
except Exception:
    pass
sys.exit(0)
