import AppKit

/// Runs the one-shot actions. Sliders live in GestureEngine because they need the finger path.
final class ActionRunner {
    static let shared = ActionRunner()
    private let c = SystemControls.shared

    func run(_ a: ActionSpec) {
        switch a.kind {
        case .playPause: c.playPause()
        case .nextTrack: c.nextTrack()
        case .previousTrack: c.previousTrack()
        case .mute: c.toggleMute()
        case .volumeUp: nudgeVolume(1.0 / 16)
        case .volumeDown: nudgeVolume(-1.0 / 16)
        case .brightnessUp: nudgeBrightness(1.0 / 16)
        case .brightnessDown: nudgeBrightness(-1.0 / 16)
        case .keyboardBacklightUp: nudgeKeyboard(1.0 / 8)
        case .keyboardBacklightDown: nudgeKeyboard(-1.0 / 8)
        case .sleepDisplay: shell("pmset displaysleepnow")
        case .screenSaver: open("/System/Library/CoreServices/ScreenSaverEngine.app")
        case .toggleDarkMode:
            shell(#"osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to not dark mode'"#)
        case .missionControl: open("/System/Applications/Mission Control.app")
        case .spotlight: tap(49, [.maskCommand])
        case .lockScreen: tap(12, [.maskControl, .maskCommand])
        case .screenshotToolbar: tap(23, [.maskCommand, .maskShift])
        case .screenshotScreen: tap(20, [.maskCommand, .maskShift])
        case .screenshotSelection: tap(21, [.maskCommand, .maskShift])
        case .middleClick: c.middleClick()
        case .rightClick: c.click(button: .right, count: 1)
        case .doubleClick: c.click(button: .left, count: 2)
        case .openApp, .openPath: open(a.text)
        case .openURL:
            let text = a.text.contains("://") ? a.text : "https://" + a.text
            if let url = URL(string: text) { NSWorkspace.shared.open(url) }
        case .runShell: shell(a.text)
        case .runShortcut: launch("/usr/bin/shortcuts", ["run", a.text])
        case .keystroke: tap(CGKeyCode(a.keyCode), a.keyMods.flags)
        default: break   // sliders are handled by the engine
        }
    }

    private func tap(_ code: CGKeyCode, _ flags: CGEventFlags) {
        c.key(code, down: true, flags: flags)
        c.key(code, down: false, flags: flags)
    }

    private func open(_ path: String) { NSWorkspace.shared.open(URL(fileURLWithPath: (path as NSString).expandingTildeInPath)) }

    private func shell(_ command: String) { launch("/bin/zsh", ["-lc", command]) }

    private func launch(_ exe: String, _ args: [String]) {
        DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: exe)
            p.arguments = args
            try? p.run()
        }
    }

    private func nudgeVolume(_ d: Float) {
        guard let v = c.volume() else { return }
        c.setVolume(v + d)
        HUD.shared.show(symbol: "speaker.wave.2.fill", level: v + d)
    }

    private func nudgeBrightness(_ d: Float) {
        let display = c.brightnessTarget()
        guard let b = c.brightness(of: display) else { return }
        c.setBrightness(b + d, of: display)
        HUD.shared.show(symbol: "sun.max.fill", level: b + d)
    }

    private func nudgeKeyboard(_ d: Float) {
        guard let k = c.keyboardBrightness() else { return }
        c.setKeyboardBrightness(k + d)
        HUD.shared.show(symbol: "light.max", level: k + d)
    }
}

extension SystemControls {
    func click(button: CGMouseButton, count: Int) {
        guard let loc = CGEvent(source: nil)?.location else { return }
        let (down, up): (CGEventType, CGEventType) = button == .right ? (.rightMouseDown, .rightMouseUp) : (.leftMouseDown, .leftMouseUp)
        for i in 1...count {
            for type in [down, up] {
                let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: loc, mouseButton: button)
                e?.setIntegerValueField(.mouseEventClickState, value: Int64(i))
                e?.post(tap: .cghidEventTap)
            }
        }
    }

    func scroll(dx: Float, dy: Float) {
        let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
                        wheel1: Int32(dy), wheel2: Int32(dx), wheel3: 0)
        e?.post(tap: .cghidEventTap)
    }
}
