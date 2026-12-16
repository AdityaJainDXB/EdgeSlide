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
/// the browser has not allowed it, it falls back to the Left/Right arrow keys.
final class VideoScrubber {
    static let shared = VideoScrubber()

    private struct Browser { let id: String; let script: (String) -> String }

    private static let browsers: [Browser] = [
        Browser(id: "com.apple.Safari") { js in
            "tell application \"Safari\" to do JavaScript \"\(js)\" in current tab of front window" },
        Browser(id: "com.google.Chrome") { js in
            "tell application \"Google Chrome\" to execute active tab of front window javascript \"\(js)\"" },
        Browser(id: "com.brave.Browser") { js in
            "tell application \"Brave Browser\" to execute active tab of front window javascript \"\(js)\"" },
        Browser(id: "com.microsoft.edgemac") { js in
            "tell application \"Microsoft Edge\" to execute active tab of front window javascript \"\(js)\"" },
        Browser(id: "company.thebrowser.Browser") { js in
            "tell application \"Arc\" to execute active tab of front window javascript \"\(js)\"" },
    ]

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

    /// Full-width swipe is about two minutes of video.
    static let secondsPerUnit: Float = 150

    func scrub(seconds: Double) {
        guard let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else { return }
        if let browser = Self.browsers.first(where: { $0.id == id }), !browserBlocked.contains(id) {
            queue.async { [self] in
                pending += seconds
                if !running { running = true; flush(browser) }
            }
        } else {
            // Arrow keys seek 5 s in most players.
            arrowAccumulator += seconds
            while abs(arrowAccumulator) >= 5 {
                SystemControls.shared.scrub(forward: arrowAccumulator > 0)
                arrowAccumulator += arrowAccumulator > 0 ? -5 : 5
            }
        }
    }

    func reset() { arrowAccumulator = 0 }

    private func flush(_ browser: Browser) {
        let seconds = pending
        pending = 0
        guard abs(seconds) > 0.05 else { running = false; return }
        let js = "(function(){var v=document.querySelector('video');if(v){v.currentTime=Math.max(0,Math.min(v.duration||1e9,v.currentTime+(\(seconds))));return 'ok'}return 'none'})()"
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", browser.script(js)]
        let err = Pipe()
        p.standardError = err
        p.standardOutput = Pipe()
        do {
            try p.run()
            p.waitUntilExit()
        } catch { running = false; return }
        if p.terminationStatus != 0 {
            // Most often: "Allow JavaScript from Apple Events" is off, or Automation was refused.
            browserBlocked = browserBlocked.union([browser.id])
            DispatchQueue.main.async {
                Live.shared.message = "Smooth scrubbing needs “Allow JavaScript from Apple Events” in your browser's developer menu. Using arrow keys instead."
            }
            // Replay the seek we could not do as arrow-key presses.
            DispatchQueue.main.async { self.scrub(seconds: seconds) }
            running = false
            return
        }
        // Anything that arrived while osascript ran goes out next.
        if abs(pending) > 0.05 { flush(browser) } else { running = false }
    }
}
