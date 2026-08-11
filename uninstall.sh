#!/bin/bash
# claude buddy uninstaller: removes the app, the launchd agent, and the hooks.
set -euo pipefail

LABEL="com.claudebuddy"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$PLIST"
rm -rf "$HOME/.claudebuddy"

python3 - <<'PY'
import json, pathlib

settings = pathlib.Path.home() / ".claude" / "settings.json"
if not settings.exists():
    raise SystemExit
try:
    data = json.loads(settings.read_text())
except Exception:
    raise SystemExit
hooks = data.get("hooks", {})
changed = False
for event, entries in list(hooks.items()):
    kept = [e for e in entries
            if not any(".claudebuddy/hook.py" in h.get("command", "")
                       for h in e.get("hooks", []))]
    if len(kept) != len(entries):
        changed = True
        if kept:
            hooks[event] = kept
        else:
            del hooks[event]
if changed:
    settings.write_text(json.dumps(data, indent=2) + "\n")
    print("hooks removed from ~/.claude/settings.json")
PY

echo "claude buddy uninstalled."
