import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct RuleEditor: View {
    @State var draft: Rule
    let isNew: Bool
    let onSave: (Rule) -> Void
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = RuleStore.shared
    @ObservedObject private var ent = Entitlements.shared
    @State private var recording = false
    @State private var monitor: Any?

    private let accent = Color(red: 0.43, green: 0.30, blue: 0.95)

    private var gestures: [Gesture] { Gesture.available(for: draft.spot) }
    private var actions: [ActionKind] { draft.gesture == .slide ? ActionKind.continuous : ActionKind.discrete }

    private var conflict: Rule? {
        store.rules.first { $0.id != draft.id && $0.spot == draft.spot && $0.gesture == draft.gesture && $0.mods == draft.mods }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(isNew ? "New gesture" : "Edit gesture").font(.title3.weight(.semibold)).padding(20)
            Form {
                Section("When") {
                    Picker("Where", selection: $draft.spot) {
                        Section("Edges") { ForEach(Spot.allCases.filter(\.isEdge)) { Text($0.title).tag($0) } }
                        Section("Corners") { ForEach(Spot.allCases.filter(\.isCorner)) { Text($0.title).tag($0) } }
                        Section("Whole pad") { ForEach(Spot.allCases.filter(\.isMultiFinger)) { Text($0.title).tag($0) } }
                    }
                    Picker("Gesture", selection: $draft.gesture) {
                        ForEach(gestures) { Text($0.title).tag($0) }
                    }
                    HStack {
                        Text("While holding")
                        Spacer()
                        ForEach(Modifier.allCases) { m in
                            Toggle(isOn: Binding(get: { draft.mods.contains(m) },
                                                 set: { if $0 { draft.mods.insert(m) } else { draft.mods.remove(m) } })) {
                                Text("\(m.symbol) \(m.name)")
                            }
                            .toggleStyle(.button)
                        }
                    }
                    if draft.mods.isEmpty {
                        note("With no key held this can fire whenever your finger brushes that zone.", "exclamationmark.triangle.fill", .orange)
                    }
                    if let c = conflict {
                        note("“\(c.action.title)” already uses this exact trigger; it will be replaced.", "exclamationmark.circle.fill", .orange)
                    }
                    if draft.gesture == .slide {
                        note("Dragging from a corner along an edge also slides that edge.", "info.circle", .secondary)
                    }
                }
                Section("Do") {
                    Picker("Action", selection: $draft.action.kind) {
                        ForEach(ActionKind.categories, id: \.self) { cat in
                            let items = actions.filter { $0.category == cat }
                            if !items.isEmpty {
                                Section(cat) { ForEach(items) { Label($0.title, systemImage: $0.symbol).tag($0) } }
                            }
                        }
                    }
                    parameter
                    if !ent.allows(draft) {
                        HStack {
                            Label("This combination is a Pro feature.", systemImage: "lock.fill").foregroundStyle(accent)
                            Spacer()
                            Button("Get Pro · $5") { NSWorkspace.shared.open(Entitlements.buyURL) }
                        }
                        .font(.callout)
                    }
                }
            }
            .formStyle(.grouped)
            HStack {
                if draft.action.isComplete, !draft.action.kind.isContinuous, ent.allows(draft) {
                    Button("Try it") { ActionRunner.shared.run(draft.action) }
                }
                Spacer()
                Button("Cancel") { stopRecording(); dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") { save() }
                    .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent).tint(accent)
                    .disabled(!draft.action.isComplete || !ent.allows(draft))
            }
            .padding(20)
        }
        .frame(width: 560, height: 560)
        .onChange(of: draft.spot) { _ in
            if !gestures.contains(draft.gesture) { draft.gesture = gestures.first ?? .tap }
        }
        .onChange(of: draft.gesture) { _ in
            if !actions.contains(draft.action.kind) { draft.action = ActionSpec() }
        }
        .onDisappear { stopRecording() }
    }

    private func note(_ text: String, _ symbol: String, _ color: Color) -> some View {
        Label(text, systemImage: symbol).font(.caption).foregroundStyle(color)
    }

    @ViewBuilder private var parameter: some View {
        switch draft.action.kind.param {
        case .none: EmptyView()
        case .app:
            HStack {
                Text(draft.action.text.isEmpty ? "No app chosen" : URL(fileURLWithPath: draft.action.text).lastPathComponent)
                    .foregroundStyle(draft.action.text.isEmpty ? .secondary : .primary)
                Spacer()
                Button("Choose…") { choose(apps: true) }
            }
        case .path:
            HStack {
                Text(draft.action.text.isEmpty ? "Nothing chosen" : draft.action.text).lineLimit(1).truncationMode(.middle)
                    .foregroundStyle(draft.action.text.isEmpty ? .secondary : .primary)
                Spacer()
                Button("Choose…") { choose(apps: false) }
            }
        case .url:
            TextField("Address", text: $draft.action.text, prompt: Text("https://example.com"))
        case .shell:
            TextField("Command", text: $draft.action.text, prompt: Text("open -a Safari"))
            note("Runs with your user's permissions, exactly as typed.", "exclamationmark.shield", .secondary)
        case .shortcut:
            TextField("Shortcut name", text: $draft.action.text, prompt: Text("Exactly as named in Shortcuts"))
        case .keystroke:
            HStack {
                Text(recording ? "Press the keys…" : draft.action.label.isEmpty ? "Not recorded" : "\(draft.action.keyMods.symbols) \(draft.action.label)")
                    .font(.system(.body, design: .monospaced))
                Spacer()
                Button(recording ? "Cancel" : "Record") { recording ? stopRecording() : startRecording() }
            }
            note("Tip: hold a different key for the gesture than the shortcut uses.", "info.circle", .secondary)
        }
    }

    // MARK: Helpers

    private func save() {
        stopRecording()
        if let c = conflict { store.delete(c) }
        onSave(draft)
        dismiss()
    }

    private func choose(apps: Bool) {
        let panel = NSOpenPanel()
        if apps {
            panel.allowedContentTypes = [.application]
            panel.directoryURL = URL(fileURLWithPath: "/Applications")
        } else {
            panel.canChooseDirectories = true
        }
        if panel.runModal() == .OK, let url = panel.url { draft.action.text = url.path }
    }

    private func startRecording() {
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            var mods = Set<Modifier>()
            let f = event.modifierFlags
            if f.contains(.control) { mods.insert(.control) }
            if f.contains(.option) { mods.insert(.option) }
            if f.contains(.shift) { mods.insert(.shift) }
            if f.contains(.command) { mods.insert(.command) }
            draft.action.keyCode = event.keyCode
            draft.action.keyMods = mods
            draft.action.label = Self.keyName(event)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        recording = false
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
    }

    private static func keyName(_ e: NSEvent) -> String {
        let names: [UInt16: String] = [
            36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 53: "Esc",
            123: "←", 124: "→", 125: "↓", 126: "↑",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
            98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        ]
        return names[e.keyCode] ?? (e.charactersIgnoringModifiers?.uppercased() ?? "Key \(e.keyCode)")
    }
}
