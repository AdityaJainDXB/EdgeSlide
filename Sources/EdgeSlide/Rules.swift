import AppKit

// MARK: Where, how, with which keys

enum Spot: String, Codable, CaseIterable, Identifiable {
    case left, right, top, bottom
    case topLeft, topRight, bottomLeft, bottomRight
    case threeFinger, fourFinger

    var id: String { rawValue }
    var isEdge: Bool { [.left, .right, .top, .bottom].contains(self) }
    var isCorner: Bool { [.topLeft, .topRight, .bottomLeft, .bottomRight].contains(self) }
    var isMultiFinger: Bool { self == .threeFinger || self == .fourFinger }
    var isVertical: Bool { self == .left || self == .right }

    var title: String {
        switch self {
        case .left: "Left edge"
        case .right: "Right edge"
        case .top: "Top edge"
        case .bottom: "Bottom edge"
        case .topLeft: "Top-left corner"
        case .topRight: "Top-right corner"
        case .bottomLeft: "Bottom-left corner"
        case .bottomRight: "Bottom-right corner"
        case .threeFinger: "Three fingers"
        case .fourFinger: "Four fingers"
        }
    }
}

enum Modifier: String, Codable, CaseIterable, Identifiable, Comparable {
    case control, option, shift, command

    var id: String { rawValue }
    static func < (a: Modifier, b: Modifier) -> Bool {
        allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)!
    }

    var symbol: String {
        switch self {
        case .control: "⌃"
        case .option: "⌥"
        case .shift: "⇧"
        case .command: "⌘"
        }
    }

    var name: String { rawValue.capitalized }

    var flag: CGEventFlags {
        switch self {
        case .control: .maskControl
        case .option: .maskAlternate
        case .shift: .maskShift
        case .command: .maskCommand
        }
    }
}

extension Set where Element == Modifier {
    var symbols: String { sorted().map(\.symbol).joined() }
    var flags: CGEventFlags { reduce(into: CGEventFlags()) { $0.insert($1.flag) } }
}

enum Gesture: String, Codable, CaseIterable, Identifiable {
    case slide, tap, doubleTap, tripleTap, longPress
    case flickUp, flickDown, flickLeft, flickRight

    var id: String { rawValue }

    var title: String {
        switch self {
        case .slide: "Slide along it"
        case .tap: "Tap"
        case .doubleTap: "Double-tap"
        case .tripleTap: "Triple-tap"
        case .longPress: "Press and hold"
        case .flickUp: "Flick up"
        case .flickDown: "Flick down"
        case .flickLeft: "Flick left"
        case .flickRight: "Flick right"
        }
    }

    var tapCount: Int? {
        switch self {
        case .tap: 1
        case .doubleTap: 2
        case .tripleTap: 3
        default: nil
        }
    }

    static func available(for spot: Spot) -> [Gesture] {
        if spot.isEdge { return allCases }
        if spot.isCorner { return allCases.filter { $0 != .slide } }
        return [.tap, .doubleTap]
    }
}

// MARK: What happens

enum ActionKind: String, Codable, CaseIterable, Identifiable {
    // Sliders (continuous: used with the Slide gesture)
    case volume, brightness, keyboardBrightness, switchApps, scrubVideo, mediaSkip, scroll
    // Sound and media
    case playPause, nextTrack, previousTrack, mute, volumeUp, volumeDown
    // Display
    case brightnessUp, brightnessDown, keyboardBacklightUp, keyboardBacklightDown
    case sleepDisplay, screenSaver, toggleDarkMode
    // System
    case missionControl, spotlight, lockScreen, screenshotToolbar, screenshotScreen, screenshotSelection
    // Pointer
    case middleClick, rightClick, doubleClick
    // Yours
    case openApp, openURL, openPath, runShell, runShortcut, keystroke
    case none
    // Added later (keep new cases at the end so saved rules keep decoding)
    case moveWindow, holdClickDrag

    var id: String { rawValue }

    var isContinuous: Bool {
        [.volume, .brightness, .keyboardBrightness, .switchApps, .scrubVideo, .mediaSkip, .scroll, .moveWindow, .holdClickDrag].contains(self)
    }

    static var continuous: [ActionKind] { allCases.filter { $0.isContinuous } }
    static var discrete: [ActionKind] { allCases.filter { !$0.isContinuous && $0 != .none } }

    enum Param { case none, app, url, path, shell, shortcut, keystroke }

    var param: Param {
        switch self {
        case .openApp: .app
        case .openURL: .url
        case .openPath: .path
        case .runShell: .shell
        case .runShortcut: .shortcut
        case .keystroke: .keystroke
        default: .none
        }
    }

    var category: String {
        switch self {
        case .volume, .brightness, .keyboardBrightness, .switchApps, .scrubVideo, .mediaSkip, .scroll: "Sliders"
        case .playPause, .nextTrack, .previousTrack, .mute, .volumeUp, .volumeDown: "Sound & media"
        case .brightnessUp, .brightnessDown, .keyboardBacklightUp, .keyboardBacklightDown,
             .sleepDisplay, .screenSaver, .toggleDarkMode: "Display"
        case .missionControl, .spotlight, .lockScreen, .screenshotToolbar, .screenshotScreen, .screenshotSelection: "System"
        case .middleClick, .rightClick, .doubleClick, .moveWindow, .holdClickDrag: "Pointer"
        case .openApp, .openURL, .openPath, .runShell, .runShortcut, .keystroke: "Yours"
        case .none: "None"
        }
    }

    static let categories = ["Sliders", "Sound & media", "Display", "System", "Pointer", "Yours"]

    var title: String {
        switch self {
        case .volume: "Volume"
        case .brightness: "Screen brightness"
        case .keyboardBrightness: "Keyboard backlight"
        case .switchApps: "Switch apps"
        case .scrubVideo: "Scrub video"
        case .mediaSkip: "Skip tracks"
        case .scroll: "Scroll"
        case .playPause: "Play / Pause"
        case .nextTrack: "Next track"
        case .previousTrack: "Previous track"
        case .mute: "Mute / Unmute"
        case .volumeUp: "Volume up one step"
        case .volumeDown: "Volume down one step"
        case .brightnessUp: "Brightness up one step"
        case .brightnessDown: "Brightness down one step"
        case .keyboardBacklightUp: "Keyboard backlight up"
        case .keyboardBacklightDown: "Keyboard backlight down"
        case .sleepDisplay: "Sleep the display"
        case .screenSaver: "Start screen saver"
        case .toggleDarkMode: "Toggle dark mode"
        case .missionControl: "Mission Control"
        case .spotlight: "Spotlight"
        case .lockScreen: "Lock screen"
        case .screenshotToolbar: "Screenshot toolbar"
        case .screenshotScreen: "Screenshot: whole screen"
        case .screenshotSelection: "Screenshot: selection"
        case .middleClick: "Middle click"
        case .rightClick: "Right click"
        case .doubleClick: "Double click"
        case .openApp: "Open an app"
        case .openURL: "Open a website"
        case .openPath: "Open a file or folder"
        case .runShell: "Run a shell command"
        case .runShortcut: "Run a Shortcuts shortcut"
        case .keystroke: "Press a keyboard shortcut"
        case .moveWindow: "Move window"
        case .holdClickDrag: "Hold click and drag"
        case .none: "Nothing"
        }
    }

    var symbol: String {
        switch self {
        case .volume, .volumeUp: "speaker.wave.2.fill"
        case .volumeDown: "speaker.wave.1.fill"
        case .mute: "speaker.slash.fill"
        case .brightness, .brightnessUp: "sun.max.fill"
        case .brightnessDown: "sun.min.fill"
        case .keyboardBrightness, .keyboardBacklightUp, .keyboardBacklightDown: "light.max"
        case .switchApps: "square.on.square"
        case .scrubVideo: "forward.frame.fill"
        case .mediaSkip: "forward.fill"
        case .scroll: "arrow.up.and.down.text.horizontal"
        case .playPause: "playpause.fill"
        case .nextTrack: "forward.end.fill"
        case .previousTrack: "backward.end.fill"
        case .sleepDisplay: "moon.fill"
        case .screenSaver: "sparkles.tv"
        case .toggleDarkMode: "circle.lefthalf.filled"
        case .missionControl: "rectangle.3.group"
        case .spotlight: "magnifyingglass"
        case .lockScreen: "lock.fill"
        case .screenshotToolbar, .screenshotScreen, .screenshotSelection: "camera.viewfinder"
        case .middleClick, .rightClick, .doubleClick: "cursorarrow.click"
        case .openApp: "app.fill"
        case .openURL: "globe"
        case .openPath: "folder.fill"
        case .runShell: "terminal.fill"
        case .runShortcut: "square.stack.3d.up.fill"
        case .keystroke: "keyboard"
        case .moveWindow: "macwindow"
        case .holdClickDrag: "hand.draw.fill"
        case .none: "nosign"
        }
    }
}

struct ActionSpec: Codable, Equatable {
    var kind: ActionKind = .none
    var text = ""                  // app / path / URL / command / shortcut name
    var keyCode: UInt16 = 0
    var keyMods: Set<Modifier> = []
    var label = ""                 // display name of the recorded key

    var title: String {
        switch kind {
        case .openApp: "Open \(URL(fileURLWithPath: text).deletingPathExtension().lastPathComponent)"
        case .openURL: "Open \(text)"
        case .openPath: "Open \(URL(fileURLWithPath: text).lastPathComponent)"
        case .runShell: "Run: \(text)"
        case .runShortcut: "Shortcut: \(text)"
        case .keystroke: "Press \(keyMods.symbols)\(label)"
        default: kind.title
        }
    }

    /// Everything the action needs has been filled in.
    var isComplete: Bool {
        switch kind.param {
        case .none: kind != .none
        case .keystroke: !label.isEmpty
        default: !text.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }
}

struct Rule: Codable, Identifiable, Equatable {
    var id = UUID()
    var enabled = true
    var spot: Spot
    var gesture: Gesture
    var mods: Set<Modifier> = []
    var action: ActionSpec
    /// Optional app scope (see AppScope.swift). nil = applies everywhere. Optional so older saved rules still decode.
    var appID: String? = nil
    var appName: String? = nil

    var summary: String {
        "\(mods.symbols.isEmpty ? "" : mods.symbols + "  ")\(gesture.title) · \(spot.title)"
    }
}

// MARK: Storage

final class RuleStore: ObservableObject {
    static let shared = RuleStore()
    private let key = "rules.v1"

    @Published var rules: [Rule] { didSet { save() } }

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let stored = try? JSONDecoder().decode(LossyRules.self, from: data).rules {
            rules = stored
        } else {
            rules = Self.defaults()
        }
        migrateBottomEdge()
    }

    /// One-time: the bottom edge used to drive the keyboard backlight. It now scrubs video
    /// (like the old Touch Bar), and the backlight moved to Option + bottom edge.
    private func migrateBottomEdge() {
        let flag = "rules.migrated.scrub"
        guard !UserDefaults.standard.bool(forKey: flag) else { return }
        UserDefaults.standard.set(true, forKey: flag)
        guard let i = rules.firstIndex(where: { $0.spot == .bottom && $0.gesture == .slide
            && $0.action.kind == .keyboardBrightness && $0.mods == [.control] }) else { return }
        rules[i].mods = [.option]
        rules.append(Rule(spot: .bottom, gesture: .slide, mods: [.control], action: ActionSpec(kind: .scrubVideo)))
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(rules) { UserDefaults.standard.set(data, forKey: key) }
    }

    static func defaults() -> [Rule] {
        func r(_ s: Spot, _ g: Gesture, _ k: ActionKind) -> Rule {
            Rule(spot: s, gesture: g, mods: [.control], action: ActionSpec(kind: k))
        }
        var out = [r(.right, .slide, .volume), r(.left, .slide, .brightness), r(.top, .slide, .switchApps),
                   r(.bottom, .slide, .scrubVideo), r(.bottom, .doubleTap, .playPause)]
        if SystemControls.shared.hasKeyboardBacklight {
            var kb = r(.bottom, .slide, .keyboardBrightness)
            kb.mods = [.option]
            out.append(kb)
        }
        return out
    }

    func resetToDefaults() { rules = Self.defaults() }

    // Lookups used by the gesture engine ---------------------------------------

    private func matches(_ spot: Spot, _ held: Set<Modifier>) -> [Rule] {
        rules.filter { $0.enabled && $0.spot == spot && $0.mods.isSubset(of: held) && $0.appliesInFrontApp && Entitlements.shared.allows($0) }
    }

    /// The most specific enabled rule for this spot, gesture and held keys.
    func rule(_ spot: Spot, _ gesture: Gesture, _ held: Set<Modifier>) -> Rule? {
        matches(spot, held).filter { $0.gesture == gesture }
            .max { ($0.mods.count, $0.appID == nil ? 0 : 1) < ($1.mods.count, $1.appID == nil ? 0 : 1) }
    }

    func hasAnyRule(_ spot: Spot, _ held: Set<Modifier>) -> Bool { !matches(spot, held).isEmpty }
    func existsAnywhere(_ spot: Spot) -> Bool { rules.contains { $0.enabled && $0.spot == spot && $0.appliesInFrontApp && Entitlements.shared.allows($0) } }

    func maxTapCount(_ spot: Spot, _ held: Set<Modifier>) -> Int {
        matches(spot, held).compactMap { $0.gesture.tapCount }.max() ?? 0
    }

    // Editing -------------------------------------------------------------------

    func upsert(_ rule: Rule) {
        if let i = rules.firstIndex(where: { $0.id == rule.id }) { rules[i] = rule } else { rules.append(rule) }
    }

    func delete(_ rule: Rule) { rules.removeAll { $0.id == rule.id } }

    func clear(_ spot: Spot) { rules.removeAll { $0.spot == spot } }

    /// Swap everything assigned to two zones of the same kind (edge with edge, corner with corner).
    func swap(_ a: Spot, _ b: Spot) {
        rules = rules.map { rule in
            var r = rule
            if rule.spot == a { r.spot = b } else if rule.spot == b { r.spot = a }
            return r
        }
    }

    func exportData() -> Data? {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? enc.encode(rules)
    }

    @discardableResult
    func importData(_ data: Data, replace: Bool) -> Bool {
        guard var incoming = try? JSONDecoder().decode([Rule].self, from: data) else { return false }
        incoming = incoming.map { var r = $0; r.id = UUID(); return r }
        rules = replace ? incoming : rules + incoming
        return true
    }

    /// Distinct (zone, gesture, modifier combination, action) choices before any app, URL,
    /// shortcut or command is filled in.
    static var possibilities: Int {
        var n = 0
        for spot in Spot.allCases {
            for g in Gesture.available(for: spot) {
                n += 16 * (g == .slide ? ActionKind.continuous.count : ActionKind.discrete.count)
            }
        }
        return n
    }
}

/// What the engine last saw, so the home screen can show it live.
final class Live: ObservableObject {
    static let shared = Live()
    @Published var activeSpot: Spot?
    @Published var message = "Hold your keys and touch the trackpad to try a gesture."
}


/// Decodes each saved rule on its own and skips the ones this version cannot read, so an older
/// build that meets a newer action loses that one rule instead of all of them.
struct LossyRules: Decodable {
    let rules: [Rule]
    private struct Slot: Decodable {
        let rule: Rule?
        init(from decoder: Decoder) throws { rule = try? Rule(from: decoder) }
    }
    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var out: [Rule] = []
        while !c.isAtEnd { if let r = try c.decode(Slot.self).rule { out.append(r) } }
        rules = out
    }
}
