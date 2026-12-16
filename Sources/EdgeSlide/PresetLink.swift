import AppKit
import SwiftUI

/// Share rules as `edgeslide://preset?d=<base64url of compact JSON>`.
/// Importing never applies anything silently: the rules are listed in a confirmation first,
/// and apps, shell commands, shortcuts, files and websites are called out by name.
enum PresetLink {
    static let scheme = "edgeslide"
    static let maxLinkLength = 8_000
    static let maxRules = 20
    static let maxText = 500

    /// Short keys keep links small. Unknown keys are ignored on decode.
    private struct Item: Codable {
        var s: String           // spot
        var g: String           // gesture
        var m: [String]?        // held modifiers
        var k: String           // action kind
        var t: String?          // action text
        var c: UInt16?          // key code
        var km: [String]?       // key modifiers
        var l: String?          // key label
    }

    private struct Payload: Codable {
        var v: Int
        var n: String?          // title
        var r: [Item]
    }

    struct Decoded {
        var title: String
        var rules: [Rule]
        var skipped: Int
    }

    // MARK: Encode

    static func link(for rules: [Rule], title: String) -> String? {
        let items = rules.prefix(maxRules).map { r in
            Item(s: r.spot.rawValue, g: r.gesture.rawValue,
                 m: r.mods.isEmpty ? nil : r.mods.sorted().map(\.rawValue),
                 k: r.action.kind.rawValue,
                 t: r.action.text.isEmpty ? nil : r.action.text,
                 c: r.action.kind == .keystroke ? r.action.keyCode : nil,
                 km: r.action.keyMods.isEmpty ? nil : r.action.keyMods.sorted().map(\.rawValue),
                 l: r.action.label.isEmpty ? nil : r.action.label)
        }
        let enc = JSONEncoder()
        enc.outputFormatting = .sortedKeys
        guard let data = try? enc.encode(Payload(v: 1, n: String(title.prefix(80)), r: Array(items))) else { return nil }
        let b64 = data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let s = "\(scheme)://preset?d=\(b64)"
        return s.count <= maxLinkLength ? s : nil
    }

    // MARK: Decode (validates every field)

    static func decode(_ string: String) -> Decoded? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count <= maxLinkLength,
              let comps = URLComponents(string: trimmed),
              comps.scheme?.lowercased() == scheme, comps.host == "preset",
              let d = comps.queryItems?.first(where: { $0.name == "d" })?.value,
              d.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) else { return nil }
        var b64 = d.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        b64 += String(repeating: "=", count: (4 - b64.count % 4) % 4)
        guard let data = Data(base64Encoded: b64),
              let p = try? JSONDecoder().decode(Payload.self, from: data), p.v == 1 else { return nil }

        var rules: [Rule] = []
        var skipped = 0
        for it in p.r.prefix(maxRules) {
            guard let spot = Spot(rawValue: it.s), let gesture = Gesture(rawValue: it.g),
                  let kind = ActionKind(rawValue: it.k), kind != .none else { skipped += 1; continue }
            let mods = (it.m ?? []).compactMap(Modifier.init(rawValue:))
            let keyMods = (it.km ?? []).compactMap(Modifier.init(rawValue:))
            guard mods.count == (it.m ?? []).count, keyMods.count == (it.km ?? []).count else { skipped += 1; continue }
            // Sliders only make sense on edges with a slide; one-shots never with a slide.
            guard kind.isContinuous == (gesture == .slide) else { skipped += 1; continue }
            let text = clean(it.t ?? "")
            guard (it.t ?? "").count <= maxText, (it.l ?? "").count <= 40 else { skipped += 1; continue }
            var action = ActionSpec(kind: kind)
            switch kind.param {
            case .none: break
            case .keystroke:
                action.keyCode = it.c ?? 0
                action.keyMods = Set(keyMods)
                action.label = clean(it.l ?? "")
            case .url:
                guard let u = URL(string: text), ["http", "https"].contains(u.scheme?.lowercased() ?? "") else { skipped += 1; continue }
                action.text = text
            default:
                action.text = text
            }
            guard action.isComplete else { skipped += 1; continue }
            rules.append(Rule(spot: spot, gesture: gesture, mods: Set(mods), action: action))
        }
        skipped += max(0, p.r.count - maxRules)
        guard !rules.isEmpty else { return nil }
        let title = clean(p.n ?? "").prefix(80)
        return Decoded(title: title.isEmpty ? "Shared preset" : String(title), rules: rules, skipped: skipped)
    }

    /// Drops control characters (newlines included) so text can't hide extra lines in the confirmation.
    private static func clean(_ s: String) -> String {
        String(s.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }.map(Character.init))
            .trimmingCharacters(in: .whitespaces)
    }

    // MARK: Copy / import

    static func copy(_ rules: [Rule], title: String) -> Bool {
        guard let s = link(for: rules, title: title) else { NSSound.beep(); return false }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
        return true
    }

    /// Shows the rules and asks before adding. Returns true if rules were added.
    @discardableResult
    static func confirmImport(_ string: String) -> Bool {
        guard let d = decode(string) else {
            let a = NSAlert()
            a.messageText = "That link could not be read"
            a.informativeText = "It is not an EdgeSlide preset link, or it is damaged or too long."
            NSApp.activate(ignoringOtherApps: true)
            a.runModal()
            return false
        }
        var lines = d.rules.map { r in "• \(r.summary): \(r.action.title)" }
        let risky = d.rules.filter { [.runShell, .openApp, .openPath, .runShortcut].contains($0.action.kind) }
        if d.skipped > 0 { lines.append("\n\(d.skipped) rule(s) in the link were not understood and will be left out.") }
        if !risky.isEmpty {
            lines.append("\nCareful: this link runs things on your Mac:")
            lines += risky.map { r in
                switch r.action.kind {
                case .runShell: "• Shell command: \(r.action.text)"
                case .openApp: "• Opens app: \(r.action.text)"
                case .openPath: "• Opens file: \(r.action.text)"
                default: "• Runs shortcut: \(r.action.text)"
                }
            }
            lines.append("Only add it if you trust whoever sent it.")
        }
        let a = NSAlert()
        a.messageText = "Add “\(d.title)”?"
        a.informativeText = lines.joined(separator: "\n")
        a.alertStyle = risky.isEmpty ? .informational : .warning
        a.addButton(withTitle: "Add \(d.rules.count) rule\(d.rules.count == 1 ? "" : "s")")
        a.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard a.runModal() == .alertFirstButtonReturn else { return false }
        d.rules.forEach { RuleStore.shared.upsert($0) }
        return true
    }

    /// Encode/decode round trip, plus a few hostile inputs. Run with EDGESLIDE_SELFTEST=1.
    static func selfCheck() -> Bool {
        let rules = Presets.all.flatMap(\.rules)
        let shellRule = rules.first { $0.action.kind == .runShell }!
        guard let s = link(for: Array(rules.prefix(maxRules)), title: "Test"), let d = decode(s) else { return false }
        let same = zip(rules.prefix(maxRules), d.rules).allSatisfy { a, b in
            a.spot == b.spot && a.gesture == b.gesture && a.mods == b.mods && a.action == b.action
        }
        let shell = link(for: [shellRule], title: "x").flatMap(decode)?.rules.first?.action.kind == .runShell
        return same && d.rules.count == min(rules.count, maxRules) && shell
            && decode("edgeslide://preset?d=!!!") == nil
            && decode("https://preset?d=e30") == nil
            && decode("edgeslide://preset?d=" + String(repeating: "A", count: maxLinkLength)) == nil
    }
}

/// Paste field for the Presets tab, a fallback for when the link can't be clicked.
struct PresetLinkBar: View {
    @State private var text = ""
    @State private var note = ""

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "link").foregroundStyle(.secondary)
            TextField("Paste a preset link (edgeslide://preset?…)", text: $text)
                .textFieldStyle(.roundedBorder)
                .onSubmit(add)
            Button("Add from link", action: add).disabled(text.isEmpty)
            Button("Copy my rules as a link") {
                note = PresetLink.copy(RuleStore.shared.rules.filter(\.enabled), title: "My EdgeSlide rules")
                    ? "Link copied." : "Too many rules for one link."
            }
            if !note.isEmpty { Text(note).font(.caption).foregroundStyle(.secondary) }
        }
    }

    private func add() {
        if PresetLink.confirmImport(text) { text = ""; note = "Added." }
    }
}
