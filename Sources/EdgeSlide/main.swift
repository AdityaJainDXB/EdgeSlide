import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let engine = GestureEngine()
    private let mouseEngine = GestureEngine()
    private var status: StatusController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        status = StatusController()
        OnlineChecks.shared.start()

        if !AXIsProcessTrusted() {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }

        MultitouchBridge.shared.onFrame = { [engine] touches, timestamp in
            engine.process(touches, at: timestamp)
        }
        MultitouchBridge.shared.onMouseFrame = { [mouseEngine] touches, timestamp in
            mouseEngine.process(MagicMouse.remap(touches, edgeFraction: Settings.shared.edgeWidth.fraction), at: timestamp)
        }
        if MultitouchBridge.shared.start() == 0 { NSLog("EdgeSlide: no multitouch device found") }

        // Devices stop reporting after sleep, so start them again on wake.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { MultitouchBridge.shared.start() }
        }

        // Never leave a mouse button held or a window half-moved.
        let release: (Notification) -> Void = { [engine, mouseEngine] _ in
            engine.cancelDragIfActive(); mouseEngine.cancelDragIfActive()
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main, using: release)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main, using: release)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main, using: release)

        if Settings.shared.showHomeAtLaunch { HomeWindow.shared.show() }
    }

    // edgeslide://preset?d=... links. Always confirmed before anything is added.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme?.lowercased() == PresetLink.scheme {
            HomeWindow.shared.show()
            PresetLink.confirmImport(url.absoluteString)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        HomeWindow.shared.show()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine.shutdown()
        mouseEngine.shutdown()
        MultitouchBridge.shared.stop()
    }
}

if ProcessInfo.processInfo.environment["EDGESLIDE_SELFTEST"] == "1" {
    let ok = PresetLink.selfCheck()
    print("PresetLink self-check:", ok ? "ok" : "FAILED")
    exit(ok ? 0 : 1)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
