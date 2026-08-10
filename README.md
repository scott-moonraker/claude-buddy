# claude buddy

The Claude Code terminal mascot, alive on top of the macOS Dock. A tiny native
Swift app: click-through, always running, never in the way.

Built 9 Aug 2026 in one afternoon with Claude Code.

![reel](media/claude-buddy-reel.mp4)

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
- **Reacts to Claude Code sessions** (via hooks, see below):
  - session working → paces back and forth ("on it")
  - Claude waiting on you → stands, looks up, taps his foot ("need you!")
  - turn finishes → celebration backflip ("that one's done!")
- **Talks** in pixel speech bubbles: time-of-day greetings, session commentary,
  idle quips every few minutes.
- **Sleeps** after ~90s of user idle (drowsy) → ~3min (asleep, floating z's),
  startles awake when you're back. Pauses and hides entirely on screen lock /
  display sleep.

## Say anything through him

```sh
echo "remember the 3pm call" > ~/.claudebuddy/say
```

Any process can write that file (140-char cap); he speaks it within a second
and the file is consumed.

## Architecture

```
~/.claudebuddy/                     <- the LIVE install (source of truth)
  ClaudeBuddy.swift                 <- the whole app, one file
  claudebuddy                       <- compiled binary (swiftc -O)
  hook.py                           <- Claude Code hook -> session state file
  sessions/<session_id>             <- "working" | "stopped" | "waiting"
  say                               <- drop text here to make him speak

~/Library/LaunchAgents/com.scottpope.claudebuddy.plist
  RunAtLoad + KeepAlive: starts at login, respawns if killed

~/.claude/settings.json  (hooks section)
  UserPromptSubmit -> hook.py working
  Stop             -> hook.py stopped
  Notification     -> hook.py waiting
  SessionEnd       -> hook.py end
```

This folder is the project archive; the app runs from `~/.claudebuddy`. After
editing the Swift here, deploy with:

```sh
cp ~/Desktop/claude-buddy/ClaudeBuddy.swift ~/.claudebuddy/
swiftc -O -o ~/.claudebuddy/claudebuddy ~/.claudebuddy/ClaudeBuddy.swift
launchctl kickstart -k gui/$(id -u)/com.scottpope.claudebuddy
```

## Tuning

Constants at the top of `ClaudeBuddy.swift`:

- `GROUND_NUDGE` — feet up/down relative to the detected Dock edge
- `PW` / `PH` — pixel size (his overall scale)
- `mascotGrid` — the body itself
- phrase pools (`idleQuips`, `workLines`, …) — what he says

## Uninstall

```sh
launchctl bootout gui/$(id -u)/com.scottpope.claudebuddy
rm ~/Library/LaunchAgents/com.scottpope.claudebuddy.plist
rm -rf ~/.claudebuddy
# then remove the four hook.py entries from ~/.claude/settings.json
```

## Known limits

- Dock span is an estimate (macOS reports the Dock's window as full-screen, so
  the true width isn't readable without Accessibility permission). Magnification
  stretch is ignored.
- If the Dock is set to auto-hide or docked left/right, he stays at his last
  known spot.
- He appears in screen recordings and screen shares — kill him first for client
  Looms: `launchctl bootout gui/$(id -u)/com.scottpope.claudebuddy`
  (bring him back with `launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.scottpope.claudebuddy.plist`).

## media/

`claude-buddy-reel.mp4` — the 33s vertical Instagram reel.
`takes/` — the five raw screen-capture takes + the ffmpeg assembly script,
in case a re-edit is ever wanted.
