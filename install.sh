#!/bin/bash
# claude buddy installer: compiles the app, installs it to ~/.claudebuddy,
# registers the launchd agent, and wires the Claude Code hooks.
set -euo pipefail

SRC="$(cd "$(dirname "$0")" && pwd)"
DEST="$HOME/.claudebuddy"
LABEL="com.claudebuddy"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

if [[ "$(uname)" != "Darwin" ]]; then
  echo "claude buddy is macOS-only (he lives on the Dock)." >&2
  exit 1
fi

if ! command -v swiftc >/dev/null; then
  echo "swiftc not found. Install the Xcode Command Line Tools first:" >&2
  echo "  xcode-select --install" >&2
  exit 1
fi

echo "==> installing to $DEST"
mkdir -p "$DEST/sessions"
cp "$SRC/ClaudeBuddy.swift" "$SRC/hook.py" "$DEST/"
chmod +x "$DEST/hook.py"

echo "==> compiling (this takes ~30s)"
swiftc -O -o "$DEST/claudebuddy" "$DEST/ClaudeBuddy.swift"

echo "==> registering launchd agent ($LABEL)"
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>$DEST/claudebuddy</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>ProcessType</key>
    <string>Interactive</string>
</dict>
</plist>
EOF
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"

echo "==> wiring Claude Code hooks into ~/.claude/settings.json"
python3 - "$DEST" <<'PY'
import json, pathlib, shutil, sys, time

dest = sys.argv[1]
settings = pathlib.Path.home() / ".claude" / "settings.json"
settings.parent.mkdir(parents=True, exist_ok=True)

data = {}
if settings.exists():
    try:
        data = json.loads(settings.read_text())
    except Exception:
        print(f"  !! could not parse {settings}; leaving it alone.")
        print(f"  !! add the hooks by hand (see README).")
        sys.exit(0)
    shutil.copy2(settings, f"{settings}.bak.{int(time.time())}")

hooks = data.setdefault("hooks", {})
events = {"UserPromptSubmit": "working", "Stop": "stopped",
          "Notification": "waiting", "SessionEnd": "end"}
changed = False
for event, state in events.items():
    cmd = f"python3 {dest}/hook.py {state}"
    entries = hooks.setdefault(event, [])
    existing = [h.get("command", "") for e in entries for h in e.get("hooks", [])]
    if not any(".claudebuddy/hook.py" in c for c in existing):
        entries.append({"hooks": [{"type": "command", "command": cmd}]})
        changed = True

if changed:
    settings.write_text(json.dumps(data, indent=2) + "\n")
    print(f"  hooks added (backup saved next to {settings})")
else:
    print("  hooks already present, nothing to do")
PY

echo
echo "done. he should be on your Dock within a couple of seconds."
echo "make him talk:  echo \"hello\" > ~/.claudebuddy/say"
