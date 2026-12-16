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
        Preset(title: "Mission Control corner", detail: "Hold Command and press and hold the bottom-left corner to open Mission Control.",
               symbol: "rectangle.on.rectangle", rules: [rule(.bottomLeft, .longPress, .missionControl, mods: [.command])]),
        Preset(title: "Play or pause anywhere", detail: "Three-finger double-tap to play or pause music and video.",
               symbol: "playpause.fill", rules: [rule(.threeFinger, .doubleTap, .playPause, mods: [])]),
        Preset(title: "Screenshot a selection", detail: "Hold Shift and double-tap the top-left corner to drag out a screenshot area.",
               symbol: "crop", rules: [rule(.topLeft, .doubleTap, .screenshotSelection, mods: [.shift])]),
        Preset(title: "Screenshot the screen", detail: "Hold Shift and triple-tap the top-left corner to save the whole screen.",
               symbol: "macwindow", rules: [rule(.topLeft, .tripleTap, .screenshotScreen, mods: [.shift])]),
        Preset(title: "Open Safari", detail: "Double-tap the top-right corner with Option held to open Safari.",
               symbol: "safari", rules: [rule(.topRight, .doubleTap, .openApp, text: "/Applications/Safari.app", mods: [.option])]),
        Preset(title: "Open Notes", detail: "Triple-tap the top-right corner to open Notes.",
               symbol: "note.text", rules: [rule(.topRight, .tripleTap, .openApp, text: "/System/Applications/Notes.app")]),
        Preset(title: "Open Downloads", detail: "Double-tap the bottom-right corner to open your Downloads folder.",
               symbol: "arrow.down.circle", rules: [rule(.bottomRight, .doubleTap, .openPath, text: "~/Downloads")]),
        Preset(title: "Brightness steps", detail: "With Option held, flick up or down the left edge for one brightness step.",
               symbol: "sun.max.fill", rules: [rule(.left, .flickUp, .brightnessUp, mods: [.option]), rule(.left, .flickDown, .brightnessDown, mods: [.option])]),
        Preset(title: "Keyboard backlight steps", detail: "With Shift held, flick up or down the left edge to change the keyboard light.",
               symbol: "light.max", rules: [rule(.left, .flickUp, .keyboardBacklightUp, mods: [.shift]), rule(.left, .flickDown, .keyboardBacklightDown, mods: [.shift])]),
        Preset(title: "Screen saver corner", detail: "Press and hold the bottom-left corner to start the screen saver.",
               symbol: "sparkles.tv", rules: [rule(.bottomLeft, .longPress, .screenSaver)]),
        Preset(title: "Mute with four fingers", detail: "Four-finger triple-tap to mute or unmute.",
               symbol: "speaker.slash", rules: [rule(.fourFinger, .tripleTap, .mute, mods: [])]),
        Preset(title: "Skip tracks by sliding", detail: "Hold Shift and slide the bottom edge to skip back and forward through tracks.",
               symbol: "music.note.list", rules: [rule(.bottom, .slide, .mediaSkip, mods: [.shift])]),
        Preset(title: "Double click from the bottom", detail: "Hold Control and double-tap the bottom edge to double-click.",
               symbol: "cursorarrow.rays", rules: [rule(.bottom, .doubleTap, .doubleClick)]),
    ]
}
