import AppKit

/// Eases a hardware level toward its target on a steady timer, so brightness changes
/// arrive as many tiny equal steps instead of the uneven jumps finger frames produce.
final class LevelSmoother {
    private var current: Float
    private var target: Float
    private var timer: DispatchSourceTimer?
    private let apply: (Float) -> Void

    init(start: Float, apply: @escaping (Float) -> Void) {
        current = start
        target = start
        self.apply = apply
    }

    func move(to level: Float) {
        target = level
        guard timer == nil else { return }
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now(), repeating: .milliseconds(8))
        t.setEventHandler { [weak self] in self?.tick() }
        timer = t
        t.resume()
    }

    private func tick() {
        let remaining = target - current
        if abs(remaining) < 0.0015 {
            current = target
            apply(current)
            stopTimer()
            return
        }
        current += remaining * 0.22
        apply(current)
    }

    /// Land exactly on the target and stop (finger lifted).
    func finish() {
        if timer != nil { current = target; apply(current); stopTimer() }
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
    }
}

/// Touch Bar-style video scrubbing. In a browser the video element is seeked directly, in
/// proportion to your finger, which is smooth and works on YouTube. Everywhere else, or when
/// the browser has not allowed it (or the tab has no video), it falls back to the Left/Right
/// arrow keys. Every failure is reported on screen, because a silent scrub looks broken.
final class VideoScrubber {
    static let shared = VideoScrubber()

    private struct Browser {
        let id: String
        let name: String
        /// Where the "allow JavaScript" switch lives, for the on-screen hint.
        let menu: String
        let script: (String) -> String
    }

    private static let browsers: [Browser] = [
        Browser(id: "com.apple.Safari", name: "Safari", menu: "Develop ▸ Developer Settings ▸ Allow JavaScript from Apple Events") { js in
            "tell application \"Safari\" to do JavaScript \"\(js)\" in current tab of front window" },
        Browser(id: "com.google.Chrome", name: "Chrome", menu: "View ▸ Developer ▸ Allow JavaScript from Apple Events") { js in
            "tell application \"Google Chrome\" to execute active tab of front window javascript \"\(js)\"" },
        Browser(id: "com.brave.Browser", name: "Brave", menu: "View ▸ Developer ▸ Allow JavaScript from Apple Events") { js in
            "tell application \"Brave Browser\" to execute active tab of front window javascript \"\(js)\"" },
        Browser(id: "com.microsoft.edgemac", name: "Edge", menu: "View ▸ Developer ▸ Allow JavaScript from Apple Events") { js in
            "tell application \"Microsoft Edge\" to execute active tab of front window javascript \"\(js)\"" },
        Browser(id: "company.thebrowser.Browser", name: "Arc", menu: "View ▸ Developer ▸ Allow JavaScript from Apple Events") { js in
            "tell application \"Arc\" to execute active tab of front window javascript \"\(js)\"" },
    ]

    private enum Failure { case javaScriptOff, automationDenied, noVideo, other }

    private let queue = DispatchQueue(label: "edgeslide.scrub")
    private var pending: Double = 0
    private var running = false
    private var blockedBrowsers = Set<String>()
    private let lock = NSLock()
    private var browserBlocked: Set<String> {
        get { lock.lock(); defer { lock.unlock() }; return blockedBrowsers }
        set { lock.lock(); blockedBrowsers = newValue; lock.unlock() }
    }
    private var arrowAccumulator: Double = 0
    /// Browsers whose JavaScript switch is off stay on arrow keys for a minute before the direct
    /// seek is tried again, so a normal user never waits on a failing osascript call each slide.
    private var retryAfter: [String: Date] = [:]
    private var tippedBrowsers = Set<String>()

    /// Full-width swipe is about two minutes of video.
    static let secondsPerUnit: Float = 150

    func scrub(seconds: Double) {
        guard let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier else { return }
        if let browser = Self.browsers.first(where: { $0.id == id }), !browserBlocked.contains(id) {
            queue.async { [self] in
                pending += seconds
                if !running { running = true; flush(browser) }
            }
        } else {
            sendArrowKeys(seconds)
        }
    }

    /// Called at the start of every slide. Forgetting the blocked browsers here means turning the
    /// browser setting on works on the very next slide, with no restart.
    func reset() {
        arrowAccumulator = 0
        lock.lock()
        let now = Date()
        blockedBrowsers = blockedBrowsers.filter { (retryAfter[$0] ?? .distantPast) > now }
        lock.unlock()
        queue.async { [self] in pending = 0 }
    }

    // MARK: Arrow keys

    private func sendArrowKeys(_ seconds: Double) {
        if !AXIsProcessTrusted() {
            // report() already rate-limits repeats, so say it on every slide: a one-time warning
            // made scrubbing look dead after the first try.
            report(symbol: "hand.raised.fill", "Accessibility is off for EdgeSlide, so it cannot press keys. Turn it on in System Settings ▸ Privacy & Security ▸ Accessibility.")
            return
        }
        arrowAccumulator += seconds
        // Arrow keys seek 5 s in most players.
        while abs(arrowAccumulator) >= 5 {
            let forward = arrowAccumulator > 0
            SystemControls.shared.scrub(forward: forward)
            arrowAccumulator += forward ? -5 : 5
            DispatchQueue.main.async { HUD.shared.showIcon(symbol: forward ? "goforward.5" : "gobackward.5") }
        }
    }

    // MARK: Direct seek in a browser

    private func flush(_ browser: Browser) {
        let seconds = pending
        pending = 0
        guard abs(seconds) > 0.05 else { running = false; return }
        // Returns "ok:<fraction played>" or "none" when the tab has no video.
        let js = "(function(){var v=document.querySelector('video');if(v){v.currentTime=Math.max(0,Math.min(v.duration||1e9,v.currentTime+(\(seconds))));return 'ok:'+(v.duration>0?v.currentTime/v.duration:0)}return 'none'})()"
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", browser.script(js)]
        // One pipe for both streams, so neither can fill up and stall the other.
        let out = Pipe()
        p.standardError = out
        p.standardOutput = out
        do {
            try p.run()
        } catch { running = false; return }
        // A hung browser or an unanswered Automation prompt must not freeze scrubbing for good.
        var timedOut = false
        let kill = DispatchWorkItem { timedOut = true; if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 2.5, execute: kill)
        let outText = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let errText = outText
        p.waitUntilExit()
        kill.cancel()

        var failure: Failure?
        if p.terminationStatus != 0 || timedOut {
            let e = errText.lowercased()
            if e.contains("turned off") || e.contains("allow javascript") { failure = .javaScriptOff }
            else if e.contains("-1743") || e.contains("not authorized") || e.contains("not allowed") { failure = .automationDenied }
            else { failure = .other }
        } else if outText.contains("none") {
            failure = .noVideo
        }

        if let failure {
            running = false
            pending = 0
            // No video in this tab is not the browser's fault: use the keys this once and keep trying
            // the direct seek. Anything else blocks the direct seek until the next slide.
            if failure != .noVideo {
                lock.lock()
                if failure == .javaScriptOff { retryAfter[browser.id] = Date().addingTimeInterval(60) }
                lock.unlock()
                browserBlocked = browserBlocked.union([browser.id])
            }
            let message: String
            switch failure {
            case .javaScriptOff:
                // Arrow keys work fine without any browser setting, so this is only an optional tip,
                // shown once per run. Anything else would nag people who never wanted a dev setting.
                lock.lock()
                let firstTime = tippedBrowsers.insert(browser.id).inserted
                lock.unlock()
                DispatchQueue.main.async { [self] in sendArrowKeys(seconds) }
                if firstTime {
                    report(symbol: "info.circle.fill", "Scrubbing in \(browser.name) jumps 5 s at a time. Optional, for smooth scrubbing: \(browser.menu).")
                }
                return
            case .automationDenied:
                message = "Allow EdgeSlide to control \(browser.name) in System Settings ▸ Privacy & Security ▸ Automation. Using arrow keys for now."
            case .noVideo:
                message = "No video found in this \(browser.name) tab. Using arrow keys."
            case .other:
                message = "\(browser.name) would not take the seek. Using arrow keys."
            }
            report(symbol: "exclamationmark.triangle.fill", message)
            DispatchQueue.main.async { [self] in sendArrowKeys(seconds) }
            return
        }

        if let range = outText.range(of: "ok:"),
           let fraction = Float(outText[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)) {
            DispatchQueue.main.async { HUD.shared.show(symbol: seconds > 0 ? "goforward" : "gobackward", level: fraction) }
        }
        // Anything that arrived while osascript ran goes out next.
        if abs(pending) > 0.05 { flush(browser) } else { running = false }
    }

    // MARK: Reporting

    private var lastReport = ""
    private var lastReportTime = Date.distantPast

    /// Puts the reason in the Home window and on screen, once every few seconds at most.
    private func report(symbol: String, _ text: String) {
        DispatchQueue.main.async { [self] in
            Live.shared.message = text
            guard text != lastReport || Date().timeIntervalSince(lastReportTime) > 8 else { return }
            lastReport = text
            lastReportTime = Date()
            HUD.shared.showNote(symbol: symbol, text: text)
        }
    }
}
