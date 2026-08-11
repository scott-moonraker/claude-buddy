# claude buddy

The Claude Code terminal mascot, alive on top of the macOS Dock. A tiny native
Swift app: click-through, always running, never in the way.

Built 9 Aug 2026 in one afternoon with Claude Code.

[▶ watch the reel](media/claude-buddy-reel.mp4)

## What he does

- **Lives on the Dock.** Feet planted exactly on the Dock's top edge, roaming
  only the Dock's actual span (estimated from icon size × item count, centered).
  Follows the Dock between displays within a second.
- **Looks like the terminal mascot.** Body reproduced cell-for-cell from a live
  Claude Code welcome screen — tall half-block pixels, #D77757, black pixel
  eyes, stubby feet.
- **Has a life.** Sits on the Dock edge with legs dangling and kicking, stands,
  waddles, sprints, hops, backflips. Blinks, watches your cursor, scurries away
  if you hover right on him.
- **Reacts to Claude Code sessions** (via hooks, wired up by the installer):
  - session working → paces back and forth ("on it")
  - Claude waiting on you → stands, looks up, taps his foot ("need you!")
  - turn finishes → celebration backflip ("that one's done!")
- **Talks** in pixel speech bubbles: time-of-day greetings, session commentary,
  idle quips every few minutes. If the `claude` CLI is installed he periodically
  writes himself fresh material (one cheap Haiku call every ~10 minutes).
- **Sleeps** after ~90s of user idle (drowsy) → ~3min (asleep, floating z's),
  startles awake when you're back. Pauses and hides entirely on screen lock /
  display sleep.

## Install

Requirements:

- macOS (he lives on the Dock — bottom-docked, not auto-hiding, works best)
- Xcode Command Line Tools for the compiler: `xcode-select --install`
- [Claude Code](https://claude.com/claude-code) — optional, but the session
  reactions and self-written quips need it

```sh
git clone https://github.com/scott-moonraker/claude-buddy.git
cd claude-buddy
./install.sh
```

The installer compiles the one Swift file to `~/.claudebuddy/`, registers a
launchd agent (starts at login, respawns if killed), and adds four hook
entries to `~/.claude/settings.json` (a timestamped backup is saved first).
He appears on the Dock a couple of seconds later.

## Say anything through him

```sh
echo "remember the 3pm call" > ~/.claudebuddy/say
```

Any process can write that file (140-char cap); he speaks it within a second
and the file is consumed.

## Architecture

```
~/.claudebuddy/                     <- the LIVE install
  ClaudeBuddy.swift                 <- the whole app, one file
  claudebuddy                       <- compiled binary (swiftc -O)
  hook.py                           <- Claude Code hook -> session state file
  sessions/<session_id>             <- "working" | "stopped" | "waiting"
  say                               <- drop text here to make him speak

~/Library/LaunchAgents/com.claudebuddy.plist
  RunAtLoad + KeepAlive: starts at login, respawns if killed

~/.claude/settings.json  (hooks section)
  UserPromptSubmit -> hook.py working
  Stop             -> hook.py stopped
  Notification     -> hook.py waiting
  SessionEnd       -> hook.py end
```

The repo is the source; the app runs from `~/.claudebuddy`. After editing the
Swift, redeploy by running `./install.sh` again.

## Tuning

Constants at the top of `ClaudeBuddy.swift`:

- `GROUND_NUDGE` — feet up/down relative to the detected Dock edge
- `PW` / `PH` — pixel size (his overall scale)
- `mascotGrid` — the body itself
- phrase pools (`idleQuips`, `workLines`, …) — what he says

## Uninstall

```sh
./uninstall.sh
```

Removes the app, the launchd agent, and the hook entries.

## Known limits

- Dock span is an estimate (macOS reports the Dock's window as full-screen, so
  the true width isn't readable without Accessibility permission). Magnification
  stretch is ignored.
- If the Dock is set to auto-hide or docked left/right, he stays at his last
  known spot.
- He appears in screen recordings and screen shares — kill him first for client
  calls: `launchctl bootout gui/$(id -u)/com.claudebuddy`
  (bring him back with `launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.claudebuddy.plist`).

## License

MIT
