import Foundation

struct Preset: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
    let symbol: String
    let rules: [Rule]
}

enum Presets {
    private static func rule(_ s: Spot, _ g: Gesture, _ k: ActionKind, text: String = "",
                             mods: Set<Modifier> = [.control]) -> Rule {
        Rule(spot: s, gesture: g, mods: mods, action: ActionSpec(kind: k, text: text))
    }

    static let all: [Preset] = [
        Preset(title: "Corner mute", detail: "Double-tap the top-right corner to mute or unmute.",
               symbol: "speaker.slash.fill", rules: [rule(.topRight, .doubleTap, .mute)]),
        Preset(title: "Screenshot corner", detail: "Double-tap the top-left corner for the screenshot toolbar.",
               symbol: "camera.viewfinder", rules: [rule(.topLeft, .doubleTap, .screenshotToolbar)]),
        Preset(title: "Flick to skip tracks", detail: "Flick right on the bottom edge for next, left for previous.",
               symbol: "forward.end.fill", rules: [rule(.bottom, .flickRight, .nextTrack), rule(.bottom, .flickLeft, .previousTrack)]),
        Preset(title: "Volume steps", detail: "With Option held, flick up or down the right edge for one volume step.",
               symbol: "speaker.wave.2.fill", rules: [rule(.right, .flickUp, .volumeUp, mods: [.option]), rule(.right, .flickDown, .volumeDown, mods: [.option])]),
        Preset(title: "Scroll with the right edge", detail: "Hold Option and slide the right edge to scroll the page under the pointer.",
               symbol: "arrow.up.and.down.text.horizontal", rules: [rule(.right, .slide, .scroll, mods: [.option])]),
        Preset(title: "Scrub video on the top edge", detail: "Hold Option and slide the top edge to seek through a video.",
               symbol: "forward.frame.fill", rules: [rule(.top, .slide, .scrubVideo, mods: [.option])]),
        Preset(title: "Move a window with the bottom edge", detail: "Hold Control and slide the bottom edge to move the window under the pointer sideways.",
               symbol: "macwindow", rules: [rule(.bottom, .slide, .moveWindow)]),
        Preset(title: "Three-finger tap = middle click", detail: "Tap with three fingers to middle-click. Turn off macOS's three-finger look-up first.",
               symbol: "cursorarrow.click", rules: [rule(.threeFinger, .tap, .middleClick, mods: [])]),
        Preset(title: "Four-finger tap: Mission Control", detail: "Tap with four fingers to open Mission Control.",
               symbol: "rectangle.3.group", rules: [rule(.fourFinger, .tap, .missionControl, mods: [])]),
        Preset(title: "Lock with a corner hold", detail: "Press and hold the bottom-right corner to lock the screen.",
               symbol: "lock.fill", rules: [rule(.bottomRight, .longPress, .lockScreen)]),
        Preset(title: "Dark mode corner", detail: "Press and hold the top-right corner to flip light and dark mode.",
               symbol: "circle.lefthalf.filled", rules: [rule(.topRight, .longPress, .toggleDarkMode)]),
        Preset(title: "Spotlight from a corner", detail: "Double-tap the bottom-left corner to open Spotlight.",
               symbol: "magnifyingglass", rules: [rule(.bottomLeft, .doubleTap, .spotlight)]),
        Preset(title: "Open Terminal", detail: "Triple-tap the bottom-left corner to open Terminal.",
               symbol: "terminal.fill", rules: [rule(.bottomLeft, .tripleTap, .openApp, text: "/System/Applications/Utilities/Terminal.app")]),
        Preset(title: "Open a website", detail: "Tap the top-left corner to open a site. Edit the rule to use your own URL.",
               symbol: "globe", rules: [rule(.topLeft, .tap, .openURL, text: "https://github.com")]),
        Preset(title: "Say something", detail: "Triple-tap the bottom-right corner to run a shell command. A harmless example to edit.",
               symbol: "waveform", rules: [rule(.bottomRight, .tripleTap, .runShell, text: "say \"Hello from EdgeSlide\"")]),
        Preset(title: "Sleep the display", detail: "Four-finger double-tap to turn the display off.",
               symbol: "moon.fill", rules: [rule(.fourFinger, .doubleTap, .sleepDisplay, mods: [])]),
        Preset(title: "Quick right click", detail: "Hold Control and tap the bottom edge to right-click.",
               symbol: "cursorarrow.click.2", rules: [rule(.bottom, .tap, .rightClick)]),
    ]
}
