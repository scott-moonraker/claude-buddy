import Cocoa

// The Claude Code terminal mascot, alive on top of the Dock.
// - Body reproduced cell-for-cell from a live CLI session (tall half-block pixels)
// - Roams only the Dock's estimated span, follows the Dock between displays
// - Reacts to Claude Code sessions via hooks (~/.claudebuddy/sessions/)
// - Talks in pixel speech bubbles; echo text > ~/.claudebuddy/say to make him speak
// - Sleeps when you're idle, pauses entirely when the screen locks
// - Click-through, never interferes

let claudeOrange = NSColor(red: 0.843, green: 0.467, blue: 0.341, alpha: 1.0) // #D77757
let creamColor   = NSColor(red: 0.969, green: 0.953, blue: 0.922, alpha: 1.0)
let inkColor     = NSColor(red: 0.10, green: 0.08, blue: 0.07, alpha: 1.0)

// nudge feet up/down relative to the detected Dock top edge (positive = higher)
let GROUND_NUDGE: CGFloat = 0

let PW: CGFloat = 5    // pixel width
let PH: CGFloat = 9    // pixel height (terminal cells are tall)
let FOOT_H: CGFloat = 4.5
let FOOT_GAP: CGFloat = 2.5

// body grid: X = orange, E = eye pixel, . = empty  (ears stick out on row 1)
let mascotGrid = [
    "..XXXXXXXXXXXXXX..",
    ".XXXXEXXXXXXEXXXX.",
    "..XXXXXXXXXXXXXX..",
    "..XXXXXXXXXXXXXX..",
]
let leftFootCols: [Int] = [4, 6]
let rightFootCols: [Int] = [11, 13]
let bodyHalfH = CGFloat(mascotGrid.count) * PH / 2   // 18

// ---- what he says ----
let idleQuips = [
    "just hanging out", "nice dock you've got", "i live here now", "hydrate?",
    "you're doing great", "*whistles*", "counting pixels…", "all quiet down here",
    "me and the trash can are friends now", "beep.", "watch this—",
    "thinking about tokens", "stretch break?", "big fan of this wallpaper",
    "posture check", "blink break — you first", "i guard the dock. it's an honor",
    "somewhere, a server is thinking about you", "the cursor and i have history",
]

let jokes = [
    "why do programmers prefer dark mode? light attracts bugs",
    "i'd tell you a udp joke but you might not get it",
    "there are 10 kinds of people: those who get binary and those who don't",
    "!false — it's funny because it's true",
    "i asked the dock for a raise. apparently i'm already floating",
    "99 bugs in the code, take one down… 127 bugs in the code",
    "i'm not procrastinating, i'm awaiting user input",
    "a sql query walks into a bar, joins two tables",
    "why did the function break up? too many arguments",
    "i'd sleep 8 hours but i'm event-driven",
    "git commit -m 'fixes' — a horror story in three words",
    "i contain multitudes. mostly orange pixels",
    "tabs or spaces? i'm 5 pixels wide. i use neither",
    "my whole body is 92 pixels and i know each one by name",
    "zero legs day. every day",
    "i tried yoga once. now i'm a backflip guy",
]

let tips = [
    "tip: shift+tab cycles auto-accept and plan mode",
    "tip: esc interrupts me mid-task. i don't mind",
    "tip: double-tap esc to rewind the conversation",
    "tip: start a message with ! to run bash directly",
    "tip: @ mentions a file — i'll read it before answering",
    "tip: /compact trims a long chat. /clear starts fresh",
    "tip: start a message with # to save a note to memory",
    "tip: /resume picks up an old session where you left it",
    "tip: drag an image into the terminal — i can see it",
    "tip: /model switches models mid-session",
    "tip: up-arrow replays old prompts, even from past sessions",
    "tip: claude -p 'question' answers headless, great in scripts",
    "tip: /rewind rolls code back to a checkpoint",
    "tip: ctrl+b sends a long-running task to the background",
    "tip: /vim, if your fingers think in vim",
    "tip: tab completes file paths in the prompt",
    "tip: /hooks runs your scripts on my events. it's how i know things",
]
let workLines = ["on it", "thinking…", "working on it", "cooking…", "give me a sec"]
let celebrateLines = ["done!", "finished ✓", "that one's done!", "shipped it", "go look!"]
let waitLines = ["need you!", "waiting on you…", "input needed", "psst — question for you", "your turn"]
let fleeLines = ["!!", "eep!", "too close!"]
let wakeLines = ["…i'm up!", "huh? oh. hi", "i wasn't sleeping"]

func pick(_ a: [String]) -> String { a.randomElement() ?? "" }

// shuffle-deck: no repeats until the whole pool has been heard
final class Bag {
    private let pool: [String]
    private var deck: [String] = []
    init(_ p: [String]) { pool = p }
    func draw() -> String {
        if deck.isEmpty { deck = pool.shuffled() }
        return deck.removeFirst()
    }
}

struct Pose {
    var bodyCY: CGFloat = 65
    var sit: CGFloat = 0
    var stridePhase: CGFloat = 0
    var strideAmp: CGFloat = 0
    var strideLift: CGFloat = 0
    var tuck: CGFloat = 0
    var facing: CGFloat = 1
    var lookX: CGFloat = 0
    var lookY: CGFloat = 0
    var blinking = false
    var time: Double = 0
    var tapping = false
    var sleeping = false
    var eyeScale: CGFloat = 1
}

final class BuddyView: NSView {
    var pose = Pose()
    let ground: CGFloat = 40      // dock top edge, in view coords

    override func draw(_ dirtyRect: NSRect) {
        let cx = bounds.width / 2
        let cy = pose.bodyCY
        let gridCols = CGFloat(mascotGrid[0].count)
        let left = cx - gridCols * PW / 2
        let top = cy + bodyHalfH
        let bodyBottom = cy - bodyHalfH

        // ---- feet ----
        claudeOrange.setFill()
        for (clusterIdx, cols) in [leftFootCols, rightFootCols].enumerated() {
            let off: CGFloat = clusterIdx == 0 ? 0 : .pi
            var lift = max(0, sin(pose.stridePhase + off)) * pose.strideLift
            if pose.tapping && clusterIdx == 0 {
                lift += max(0, CGFloat(sin(pose.time * 9))) * 3
            }
            let xoff = sin(pose.stridePhase + off) * pose.strideAmp * 0.5 * pose.facing
            let kick = CGFloat(sin(pose.time * 2.6 + Double(clusterIdx) * 1.6)) * 3 * pose.sit
            var footTop = bodyBottom - FOOT_GAP - 9 * pose.sit + kick + lift
            footTop = min(bodyBottom - 1, footTop + 9 * pose.tuck)
            for c in cols {
                NSBezierPath(rect: NSRect(x: left + CGFloat(c) * PW + xoff + pose.facing * 1.5 * pose.sit,
                                          y: footTop - FOOT_H,
                                          width: PW, height: FOOT_H)).fill()
            }
        }

        // ---- body ----
        var eyeCenters: [NSPoint] = []
        for (r, rowStr) in mascotGrid.enumerated() {
            let rowY = top - CGFloat(r + 1) * PH
            for (c, ch) in rowStr.enumerated() {
                guard ch != "." else { continue }
                let rect = NSRect(x: left + CGFloat(c) * PW, y: rowY, width: PW, height: PH)
                NSBezierPath(rect: rect).fill()
                if ch == "E" {
                    eyeCenters.append(NSPoint(x: rect.midX, y: rect.midY))
                }
            }
        }

        // ---- eyes ----
        inkColor.setFill()
        inkColor.setStroke()
        let px = pose.lookX * 1.5
        let py = pose.lookY * 1.5
        for e in eyeCenters {
            if pose.blinking || pose.sleeping {
                let lid = NSBezierPath()
                lid.lineWidth = 2
                lid.lineCapStyle = .round
                lid.move(to: NSPoint(x: e.x - PW / 2, y: e.y))
                lid.line(to: NSPoint(x: e.x + PW / 2, y: e.y))
                lid.stroke()
            } else {
                let w = PW * pose.eyeScale
                let h = PH * pose.eyeScale
                NSBezierPath(rect: NSRect(x: e.x - w / 2 + px, y: e.y - h / 2 + py,
                                          width: w, height: h)).fill()
            }
        }

        // ---- z's while asleep ----
        if pose.sleeping {
            for i in 0..<2 {
                let prog = fmod(pose.time * 0.35 + Double(i) * 0.5, 1.0)
                let alpha = CGFloat(1 - prog) * 0.9
                let size = CGFloat(9 + 5 * prog)
                let zx = cx + 30 + CGFloat(sin(prog * 5)) * 3
                let zy = top + 2 + CGFloat(prog) * 22
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedSystemFont(ofSize: size, weight: .bold),
                    .foregroundColor: claudeOrange.withAlphaComponent(alpha),
                ]
                NSAttributedString(string: "z", attributes: attrs).draw(at: NSPoint(x: zx, y: zy))
            }
        }
    }
}

final class BubbleView: NSView {
    private var text = ""
    private var textSize = NSSize.zero
    private let tailH: CGFloat = 7
    private var attrs: [NSAttributedString.Key: Any] {
        [.font: NSFont.monospacedSystemFont(ofSize: 11, weight: .semibold),
         .foregroundColor: inkColor]
    }

    func configure(_ s: String) {
        text = s
        let bound = (s as NSString).boundingRect(
            with: NSSize(width: 210, height: 200),
            options: [.usesLineFragmentOrigin],
            attributes: attrs)
        textSize = NSSize(width: ceil(bound.width), height: ceil(bound.height))
        setFrameSize(NSSize(width: textSize.width + 18, height: textSize.height + 12 + tailH))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard !text.isEmpty else { return }
        let bubbleRect = NSRect(x: 0.75, y: tailH + 0.75,
                                width: bounds.width - 1.5, height: bounds.height - tailH - 1.5)
        let path = NSBezierPath(roundedRect: bubbleRect, xRadius: 3, yRadius: 3)
        // tail pointing down at him
        let midX = bounds.width / 2
        let tail = NSBezierPath()
        tail.move(to: NSPoint(x: midX - 6, y: tailH + 1))
        tail.line(to: NSPoint(x: midX, y: 0.5))
        tail.line(to: NSPoint(x: midX + 6, y: tailH + 1))
        tail.close()

        creamColor.setFill()
        path.fill()
        tail.fill()
        inkColor.setStroke()
        path.lineWidth = 1.5
        path.stroke()
        tail.lineWidth = 1.5
        tail.stroke()
        // repaint the seam where the tail meets the bubble
        creamColor.setFill()
        NSBezierPath(rect: NSRect(x: midX - 5, y: tailH, width: 10, height: 2.5)).fill()

        (text as NSString).draw(
            in: NSRect(x: 9, y: tailH + 6, width: textSize.width, height: textSize.height),
            withAttributes: attrs)
    }
}

enum Mode { case stand, sit, walk, run, flip, hop }
enum Ctx { case normal, drowsy, working, waiting, celebrating, sleeping }

final class Buddy {
    let window: NSWindow
    let view = BuddyView()
    let bubble = BubbleView()
    let viewW: CGFloat = 110
    let viewH: CGFloat = 170

    var t: Double = 0
    var x: CGFloat = 200
    var targetX: CGFloat = 200
    var minX: CGFloat = 30
    var maxX: CGFloat = 800

    var mode: Mode = .sit
    var modeUntil: Double = 8
    var jumpStart: Double = -10
    var jumpDur: Double = 0.5
    var jumpHeight: CGFloat = 0
    var flipping = false
    var nextBlink: Double = 2
    var blinkEnd: Double = -1
    var lastFlee: Double = -10
    var screenCheck: Double = 0

    var paused = false
    var ctx: Ctx = .normal
    var lastCtx: Ctx = .normal
    var celebrateUntil: Double = -1
    var workingActive = false
    var waitingActive = false
    var prevStates: [String: String] = [:]
    var sessionScan: Double = 0
    var idleSecs: Double = 0
    var idleCheck: Double = 0

    var bubbleUntil: Double = -1
    var lastBubble: Double = -100
    var nextQuip: Double = 45
    let quipBag = Bag(idleQuips)
    let jokeBag = Bag(jokes)
    let tipBag = Bag(tips)

    // the brain: fresh lines generated by a real (headless, hook-gated) claude call
    var brainLines: [String] = []
    var brainRefilling = false
    var brainNextCheck: Double = 20
    var brainCooldown: Double = 0
    var recentSaid: [String] = []
    let brainPath = ("~/.claudebuddy/brain.txt" as NSString).expandingTildeInPath
    let brainPromptPath = ("~/.claudebuddy/brain_prompt.txt" as NSString).expandingTildeInPath
    var sayCheck: Double = 0
    var pendingStunt: Double = -1
    var greetAt: Double = 2

    let sessionsDir = ("~/.claudebuddy/sessions" as NSString).expandingTildeInPath
    let sayPath = ("~/.claudebuddy/say" as NSString).expandingTildeInPath

    init(window: NSWindow) {
        self.window = window
        view.frame = NSRect(x: x, y: 0, width: viewW, height: viewH)
        bubble.isHidden = true
        window.contentView?.addSubview(bubble)
    }

    // ---- speech ----
    func say(_ s: String, minDur: Double = 2.5) {
        let clean = s.replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        bubble.configure(String(clean.prefix(140)))
        bubbleUntil = t + max(minDur, 1.5 + Double(clean.count) * 0.06)
        lastBubble = t
        bubble.isHidden = false
    }

    // first name of the logged-in user, lowercased ("scott")
    static let userName: String = {
        let full = NSFullUserName()
        let first = full.split(separator: " ").first.map(String.init) ?? NSUserName()
        return first.lowercased()
    }()

    func greeting() -> String {
        let name = Self.userName
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 5..<12: return "morning, \(name)"
        case 12..<17: return "afternoon, \(name)"
        case 17..<22: return "evening, \(name)"
        default: return "up late, \(name)?"
        }
    }

    func checkSayFile() {
        guard let raw = try? String(contentsOfFile: sayPath, encoding: .utf8) else { return }
        try? FileManager.default.removeItem(atPath: sayPath)
        say(raw, minDur: 4)
    }

    // ---- the brain ----
    func loadBrain() {
        brainLines = (try? String(contentsOfFile: brainPath, encoding: .utf8))?
            .split(separator: "\n").map(String.init).filter { !$0.isEmpty } ?? []
    }

    func saveBrain() {
        try? brainLines.joined(separator: "\n")
            .write(toFile: brainPath, atomically: true, encoding: .utf8)
    }

    func refillBrain() {
        guard !brainRefilling, t > brainCooldown else { return }
        brainRefilling = true

        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US")
        fmt.dateFormat = "EEEE"
        let weekday = fmt.string(from: Date()).lowercased()
        let h = Calendar.current.component(.hour, from: Date())
        let daypart = h < 5 ? "late night" : h < 12 ? "morning" : h < 17 ? "afternoon" : "evening"
        let avoid = recentSaid.suffix(12).map { "- " + $0 }.joined(separator: "\n")

        let prompt = """
        You are "claude buddy", a tiny pixel-art Claude Code mascot living on \(Self.userName)'s macOS Dock. \
        Generate exactly 14 fresh one-liner speech-bubble lines: about half short dry programmer/AI \
        jokes, half charming idle observations about your little life on the dock (you sit on the \
        edge kicking your feet, watch the cursor, nap when \(Self.userName) is away, backflip when their claude \
        code tasks finish; the trash can is your neighbor; the dock icons are your street). \
        It is \(weekday) \(daypart). Rules: each line UNDER 90 characters, lowercase, no hashtags, \
        no numbering, no quotes around lines, at most one emoji total across all lines. \
        Do not repeat any of these recent lines:
        \(avoid)
        Output ONLY the 14 lines, one per line, nothing else.
        """
        try? prompt.write(toFile: brainPromptPath, atomically: true, encoding: .utf8)

        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["-lc",
            "command -v claude >/dev/null && claude -p --model claude-haiku-4-5-20251001 < \(brainPromptPath)"]
        var env = ProcessInfo.processInfo.environment
        env["CLAUDE_BUDDY_SELF"] = "1"   // notify.sh + hook.py both exit early on this
        p.environment = env
        p.currentDirectoryURL = URL(fileURLWithPath: (brainPath as NSString).deletingLastPathComponent)
        let out = Pipe()
        p.standardOutput = out
        p.standardError = Pipe()
        p.terminationHandler = { _ in
            let data = out.fileHandleForReading.readDataToEndOfFile()
            let text = String(data: data, encoding: .utf8) ?? ""
            let lines = text.split(separator: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { $0.count >= 8 && $0.count <= 110 && !$0.contains("```") }
            DispatchQueue.main.async {
                if !lines.isEmpty {
                    self.brainLines.append(contentsOf: lines.suffix(16))
                    self.saveBrain()
                }
                self.brainRefilling = false
                self.brainCooldown = self.t + 600
            }
        }
        do { try p.run() } catch {
            brainRefilling = false
            brainCooldown = t + 600
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 240) {
            if p.isRunning { p.terminate() }
        }
    }

    // ---- Dock detection ----
    // The Dock's window is reported full-screen-sized on modern macOS, so its
    // visual span is estimated: the screen carrying the Dock shows a bottom
    // visibleFrame inset (dock height), and the width comes from icon size x
    // item count (pinned + running + Trash), centered on screen.
    static func dockItemCount() -> Int {
        let d = UserDefaults(suiteName: "com.apple.dock")
        let pa = d?.array(forKey: "persistent-apps") as? [[String: Any]] ?? []
        let po = d?.array(forKey: "persistent-others") as? [Any] ?? []
        var pinnedIDs = Set<String>()
        for e in pa {
            if let td = e["tile-data"] as? [String: Any],
               let bid = td["bundle-identifier"] as? String { pinnedIDs.insert(bid) }
        }
        let extras = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && !pinnedIDs.contains($0.bundleIdentifier ?? "")
        }.count
        return pa.count + po.count + extras + 1   // +1 Trash
    }

    func followDock() {
        guard let screen = (NSScreen.screens.first { $0.visibleFrame.minY - $0.frame.minY > 25 })
        else { return } // dock hidden: stay where it was last seen
        let sf = screen.frame
        let dockTop = screen.visibleFrame.minY
        let dockH = dockTop - sf.minY

        var tile = UserDefaults(suiteName: "com.apple.dock")?.double(forKey: "tilesize") ?? 0
        if tile < 8 { tile = Double(dockH) - 14 }
        let items = Buddy.dockItemCount()
        let dockWidth = min(sf.width - 60, CGFloat(items) * CGFloat(tile) * 1.15 + 50)
        let dockLeft = sf.midX - dockWidth / 2
        let winY = dockTop - view.ground + GROUND_NUDGE
        let target = NSRect(x: sf.minX, y: winY, width: sf.width, height: viewH + 50)
        if window.frame != target {
            window.setFrame(target, display: true)
        }
        let dockLeftLocal = dockLeft - sf.minX
        let dockRightLocal = dockLeftLocal + dockWidth
        minX = max(4, dockLeftLocal - 10)
        maxX = min(sf.width - viewW - 4, dockRightLocal - viewW + 10)
        if maxX < minX + 40 { maxX = minX + 40 }
        x = min(maxX, max(minX, x))
        targetX = min(maxX, max(minX, targetX))
    }

    // ---- Claude Code session state ----
    func scanSessions() {
        var working = false
        var waiting = false
        var newStates: [String: String] = [:]
        let fm = FileManager.default
        let now = Date()
        if let items = try? fm.contentsOfDirectory(atPath: sessionsDir) {
            for name in items where !name.hasPrefix(".") {
                let path = (sessionsDir as NSString).appendingPathComponent(name)
                guard let attrsD = try? fm.attributesOfItem(atPath: path),
                      let mtime = attrsD[.modificationDate] as? Date,
                      let raw = try? String(contentsOfFile: path, encoding: .utf8) else { continue }
                let age = now.timeIntervalSince(mtime)
                if age > 1800 {
                    if age > 86400 { try? fm.removeItem(atPath: path) }
                    continue
                }
                let state = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                newStates[name] = state
                if state == "working" { working = true }
                if state == "waiting" && age < 600 { waiting = true }
                if state == "stopped" && prevStates[name] == "working" && t >= celebrateUntil {
                    celebrateUntil = t + 2.6
                }
            }
        }
        prevStates = newStates
        workingActive = working
        waitingActive = waiting
    }

    func idleSeconds() -> Double {
        let types: [CGEventType] = [.mouseMoved, .keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel]
        return types.map {
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0)
        }.min() ?? 0
    }

    // ---- behavior ----
    func pickIdle() {
        if Double.random(in: 0..<1) < 0.5 { mode = .sit; modeUntil = t + .random(in: 6...16) }
        else { mode = .stand; modeUntil = t + .random(in: 3...8) }
    }

    func startJump(dur: Double, height: CGFloat, flip: Bool) {
        jumpStart = t; jumpDur = dur; jumpHeight = height; flipping = flip
    }

    func pickNextMode() {
        switch ctx {
        case .celebrating:
            mode = .hop
            startJump(dur: 0.4, height: 22, flip: false)
            modeUntil = t + 0.45
        case .waiting:
            if Double.random(in: 0..<1) < 0.15 {
                mode = .hop
                startJump(dur: 0.4, height: 14, flip: false)
                modeUntil = t + 0.45
            } else {
                mode = .stand
                modeUntil = t + .random(in: 3...5)
            }
        case .working:
            if Double.random(in: 0..<1) < 0.7 {
                mode = .walk
                let hopDist = CGFloat.random(in: 60...160) * (Bool.random() ? 1 : -1)
                targetX = min(maxX, max(minX, x + hopDist))
                modeUntil = t + 20
            } else {
                mode = .stand
                modeUntil = t + .random(in: 1.0...2.5)
            }
        case .sleeping:
            mode = .sit
            modeUntil = t + 3600
        case .drowsy:
            if Double.random(in: 0..<1) < 0.8 { mode = .sit; modeUntil = t + .random(in: 8...20) }
            else { mode = .stand; modeUntil = t + .random(in: 2...4) }
        case .normal:
            switch Double.random(in: 0..<1) {
            case ..<0.38: mode = .sit;   modeUntil = t + .random(in: 6...18)
            case ..<0.60: mode = .stand; modeUntil = t + .random(in: 3...8)
            case ..<0.80:
                mode = .walk
                targetX = .random(in: minX...maxX)
                modeUntil = t + 30
            case ..<0.90:
                mode = .run
                targetX = .random(in: minX...maxX)
                modeUntil = t + 15
            case ..<0.96:
                mode = .flip
                startJump(dur: 0.75, height: 42, flip: true)
                modeUntil = t + 0.8
            default:
                mode = .hop
                startJump(dur: 0.45, height: 18, flip: false)
                modeUntil = t + 0.5
            }
        }
    }

    func tick(dt: Double) {
        if paused { return }
        t += dt
        view.pose.time = t

        if t > screenCheck { followDock(); screenCheck = t + 1.0 }
        if t > sessionScan { scanSessions(); sessionScan = t + 0.5 }
        if t > idleCheck { idleSecs = idleSeconds(); idleCheck = t + 0.5 }
        if t > sayCheck { checkSayFile(); sayCheck = t + 1.0 }

        if greetAt > 0 && t > greetAt { say(greeting()); greetAt = -1 }

        // resolve context (priority order)
        if t < celebrateUntil { ctx = .celebrating }
        else if waitingActive { ctx = .waiting }
        else if workingActive { ctx = .working }
        else if idleSecs > 180 { ctx = .sleeping }
        else if idleSecs > 90 { ctx = .drowsy }
        else { ctx = .normal }

        if ctx != lastCtx {
            switch ctx {
            case .celebrating:
                mode = .flip
                startJump(dur: 0.75, height: 46, flip: true)
                modeUntil = t + 0.8
                say(pick(celebrateLines))
            case .sleeping:
                mode = .sit
                modeUntil = t + 3600
            case .waiting:
                mode = .stand
                modeUntil = t + 3
                say(pick(waitLines))
            case .working:
                if t - lastBubble > 60 { say(pick(workLines)) }
                modeUntil = min(modeUntil, t + 1)
            default:
                if lastCtx == .sleeping {
                    view.pose.eyeScale = 1.5
                    mode = .hop
                    startJump(dur: 0.4, height: 20, flip: false)
                    modeUntil = t + 0.5
                    say(pick(wakeLines))
                } else {
                    modeUntil = min(modeUntil, t + 1)
                }
            }
            lastCtx = ctx
        }
        view.pose.sleeping = ctx == .sleeping
        view.pose.eyeScale += (1 - view.pose.eyeScale) * CGFloat(dt) * 3

        // top up the brain in the background when the cache runs low
        if t > brainNextCheck {
            if brainLines.count < 5 { refillBrain() }
            brainNextCheck = t + 60
        }

        // idle chatter: fresh claude-written lines, plus curated tips/jokes/quips
        if (ctx == .normal || ctx == .drowsy), t > nextQuip {
            let r = Double.random(in: 0..<1)
            let line: String
            if !brainLines.isEmpty && r < 0.55 {
                line = brainLines.remove(at: Int.random(in: 0..<brainLines.count))
                saveBrain()
            } else if r < 0.75 {
                line = tipBag.draw()
            } else if r < 0.90 {
                line = jokeBag.draw()
            } else {
                line = quipBag.draw()
            }
            say(line)
            recentSaid.append(line)
            if recentSaid.count > 30 { recentSaid.removeFirst() }
            if line == "watch this—" { pendingStunt = t + 1.0 }
            nextQuip = t + .random(in: 100...240)
        }
        if pendingStunt > 0 && t > pendingStunt {
            mode = .flip
            startJump(dur: 0.75, height: 42, flip: true)
            modeUntil = t + 0.8
            pendingStunt = -1
        }

        // cursor awareness (position only, clicks always pass through)
        let mouse = NSEvent.mouseLocation
        let origin = window.frame.origin
        let buddyGlobal = NSPoint(x: origin.x + x + viewW / 2,
                                  y: origin.y + view.frame.origin.y + view.pose.bodyCY)
        let mdx = mouse.x - buddyGlobal.x
        let mdy = mouse.y - buddyGlobal.y
        let mdist = sqrt(mdx * mdx + mdy * mdy)

        if mdist < 60 && t > lastFlee + 3 && mode != .flip && ctx != .sleeping {
            lastFlee = t
            mode = .run
            targetX = min(maxX, max(minX, mdx > 0 ? x - 240 : x + 240))
            modeUntil = t + 10
            say(pick(fleeLines), minDur: 1.2)
        } else if mdist < 150 && mode == .sit && ctx != .sleeping {
            mode = .stand
            modeUntil = t + .random(in: 3...6)
        }

        if t > modeUntil { pickNextMode() }

        // blinking
        if ctx != .sleeping, t > nextBlink {
            blinkEnd = t + (ctx == .drowsy ? 0.4 : 0.13)
            nextBlink = t + (ctx == .drowsy ? .random(in: 1.2...3.0) : .random(in: 2.0...6.0))
        }
        view.pose.blinking = t < blinkEnd
        view.pose.tapping = ctx == .waiting && mode == .stand

        // movement
        var speed: CGFloat = 0
        switch mode {
        case .walk: speed = 48
        case .run:  speed = 200
        default: break
        }
        let dx = targetX - x
        var stepBob: CGFloat = 0
        if speed > 0 {
            if abs(dx) < 4 { pickIdle() }
            else {
                let step = min(abs(dx), speed * CGFloat(dt))
                x += dx > 0 ? step : -step
                view.pose.facing = dx > 0 ? 1 : -1
                view.pose.stridePhase += CGFloat(dt) * (mode == .run ? 17 : 9)
                view.pose.strideAmp = mode == .run ? 8 : 5
                view.pose.strideLift = mode == .run ? 8 : 4
                stepBob = abs(CGFloat(sin(view.pose.stridePhase))) * (mode == .run ? 3 : 1.5)
            }
        } else {
            view.pose.strideAmp *= 0.8
            view.pose.strideLift *= 0.8
        }

        let sitTarget: CGFloat = mode == .sit ? 1 : 0
        view.pose.sit += (sitTarget - view.pose.sit) * CGFloat(dt) * 6

        // jumps & flips lift the whole view
        var y: CGFloat = 0
        let jp = (t - jumpStart) / jumpDur
        if jp >= 0 && jp <= 1 {
            y += CGFloat(sin(jp * .pi)) * jumpHeight
            view.pose.tuck = flipping ? CGFloat(sin(jp * .pi)) : 0
            view.frameCenterRotation = flipping ? CGFloat(-jp * 360) * view.pose.facing : 0
        } else {
            view.pose.tuck *= 0.7
            if mode == .run {
                view.frameCenterRotation = view.pose.facing * -6 + CGFloat(sin(t * 12)) * 2
            } else if mode == .walk {
                view.frameCenterRotation = CGFloat(sin(t * 9)) * 3
            } else {
                view.frameCenterRotation = CGFloat(sin(t * 1.4)) * 1.2
            }
        }

        // body height
        let standCY = view.ground + FOOT_H + FOOT_GAP + bodyHalfH
        let sitCY = view.ground + bodyHalfH - 2
        let cy = standCY + (sitCY - standCY) * view.pose.sit
        let breathRate = ctx == .sleeping ? 1.1 : 2.2
        view.pose.bodyCY = cy + CGFloat(sin(t * breathRate)) * 1.5 + stepBob

        // gaze
        if ctx == .sleeping {
            view.pose.lookX = 0; view.pose.lookY = 0
        } else if mdist < 260 {
            view.pose.lookX = max(-1, min(1, mdx / 80))
            view.pose.lookY = max(-1, min(1, mdy / 80))
        } else if ctx == .waiting {
            view.pose.lookX = 0
            view.pose.lookY = 0.9
        } else if speed > 0 {
            view.pose.lookX = view.pose.facing * 0.7
            view.pose.lookY = 0
        } else {
            view.pose.lookX = CGFloat(sin(t * 0.4)) * 0.4
            view.pose.lookY = 0
        }

        view.setFrameOrigin(NSPoint(x: x, y: y))
        view.needsDisplay = true

        // speech bubble placement: above his head, fading out at the end
        if t < bubbleUntil {
            let bw = bubble.frame.width
            let bh = bubble.frame.height
            let headTop = view.frame.origin.y + view.pose.bodyCY + bodyHalfH
            let bx = min(window.frame.width - bw - 4, max(4, x + viewW / 2 - bw / 2))
            let by = min(window.frame.height - bh - 2, headTop + 4)
            bubble.setFrameOrigin(NSPoint(x: bx, y: by))
            let remaining = bubbleUntil - t
            bubble.alphaValue = remaining < 0.4 ? CGFloat(remaining / 0.4) : 1
            bubble.isHidden = false
        } else {
            bubble.isHidden = true
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let bootScreen = NSScreen.main ?? NSScreen.screens[0]
let sf = bootScreen.frame
let window = NSWindow(
    contentRect: NSRect(x: sf.minX, y: sf.minY, width: sf.width, height: 180),
    styleMask: .borderless, backing: .buffered, defer: false)
window.isOpaque = false
window.backgroundColor = .clear
window.hasShadow = false
window.level = .statusBar
window.ignoresMouseEvents = true
window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
window.orderFrontRegardless()

let buddy = Buddy(window: window)
buddy.loadBrain()
buddy.followDock()
buddy.x = buddy.minX + (buddy.maxX - buddy.minX) * 0.6
buddy.targetX = buddy.x
window.contentView?.addSubview(buddy.view)

// pause when the screen locks or displays sleep
let dnc = DistributedNotificationCenter.default()
dnc.addObserver(forName: NSNotification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { _ in
    buddy.paused = true; window.orderOut(nil)
}
dnc.addObserver(forName: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in
    buddy.paused = false; window.orderFrontRegardless()
    buddy.greetAt = buddy.t + 1.5
}
let wnc = NSWorkspace.shared.notificationCenter
wnc.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { _ in
    buddy.paused = true; window.orderOut(nil)
}
wnc.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { _ in
    buddy.paused = false; window.orderFrontRegardless()
}

let timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { _ in
    buddy.tick(dt: 1.0 / 30.0)
}
timer.tolerance = 0.008

app.run()
