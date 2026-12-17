import SwiftUI
import UniformTypeIdentifiers

private enum Tab: String, CaseIterable, Identifiable {
    case gestures = "Gestures", presets = "Presets", settings = "Settings", pro = "Pro"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .gestures: "hand.point.up.left.fill"
        case .presets: "square.grid.2x2.fill"
        case .settings: "gearshape.fill"
        case .pro: "star.fill"
        }
    }
}

private let accent = Color(red: 0.43, green: 0.30, blue: 0.95)

struct HomeView: View {
    @ObservedObject private var store = RuleStore.shared
    @ObservedObject private var live = Live.shared
    @ObservedObject private var online = OnlineChecks.shared
    @ObservedObject private var ent = Entitlements.shared
    @State private var tab: Tab = Tab(rawValue: ProcessInfo.processInfo.environment["EDGESLIDE_TAB"] ?? "") ?? .gestures
    @State private var selected: Spot?
    @State private var editing: Rule?
    @State private var enabled = Settings.shared.enabled
    @State private var trusted = AXIsProcessTrusted()

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            Group {
                switch tab {
                case .gestures: gestures
                case .presets: PresetsView()
                case .settings: SettingsView()
                case .pro: LicenseView()
                }
            }
            Divider()
            footer
        }
        .sheet(item: $editing) { rule in
            RuleEditor(draft: rule, isNew: !store.rules.contains { $0.id == rule.id }) { store.upsert($0) }
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            trusted = AXIsProcessTrusted()
        }
    }

    // MARK: Header / footer

    private var header: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("EdgeSlide").font(.title2.weight(.semibold))
                Text("\(store.rules.filter { $0.enabled && ent.allows($0) }.count) active gestures · \(RuleStore.possibilities.formatted())+ ways to combine them")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Picker("", selection: $tab) {
                ForEach(Tab.allCases) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden().frame(width: 390)
            Spacer()
            if ent.isPro {
                Label(ent.tier == .admin ? "Owner" : "Pro", systemImage: "checkmark.seal.fill")
                    .font(.callout.weight(.medium)).foregroundStyle(accent)
            } else {
                Button("Get Pro · $5") { tab = .pro }.buttonStyle(.borderedProminent).tint(accent)
            }
            Toggle("On", isOn: Binding(get: { enabled }, set: { enabled = $0; Settings.shared.enabled = $0 }))
                .toggleStyle(.switch)
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if trusted {
                Image(systemName: "dot.radiowaves.left.and.right").foregroundStyle(accent)
                Text(live.message).lineLimit(1)
                if let v = online.updateVersion {
                    Spacer()
                    Text("Version \(v) is out").foregroundStyle(.secondary)
                    Button("What's new") { NSWorkspace.shared.open(URL(string: "https://github.com/AdityaJainDXB/EdgeSlide/releases/tag/v\(v)")!) }
                        .buttonStyle(.link)
                    // Same asset name the Homebrew cask downloads.
                    Button("Download") { NSWorkspace.shared.open(URL(string: "https://github.com/AdityaJainDXB/EdgeSlide/releases/download/v\(v)/EdgeSlide-\(v).zip")!) }
                        .buttonStyle(.borderedProminent).controlSize(.small)
                }
            } else {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                Text("EdgeSlide needs Accessibility access to read the trackpad and send actions.")
                Button("Allow…") {
                    _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
                }
            }
            Spacer()
        }
        .font(.callout).padding(.horizontal, 20).padding(.vertical, 8)
        .background(.bar)
    }

    // MARK: Gestures tab

    private var visibleRules: [Rule] {
        guard let s = selected else { return store.rules }
        return store.rules.filter { $0.spot == s }
    }

    private var gestures: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 12) {
                Text("Your trackpad").font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                TrackpadMap(selected: $selected)
                Text("Click a zone to see what it does. It lights up when you touch it.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(20).frame(width: 470)
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                listHeader
                if visibleRules.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(visibleRules) { rule in
                                RuleRow(rule: rule,
                                        toggle: { var r = rule; r.enabled.toggle(); store.upsert(r) },
                                        edit: { editing = rule },
                                        remove: { store.delete(rule) })
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private var listHeader: some View {
        HStack {
            Text(selected?.title ?? "All gestures").font(.headline)
            Spacer()
            if let s = selected {
                Menu {
                    ForEach(Spot.allCases.filter { $0 != s && $0.isEdge == s.isEdge && $0.isCorner == s.isCorner && !$0.isMultiFinger }) { other in
                        Button("Swap with \(other.title)") { store.swap(s, other); selected = other }
                    }
                    Divider()
                    Button("Clear this zone", role: .destructive) { store.clear(s) }
                } label: { Label("Zone", systemImage: "arrow.left.arrow.right") }
                .menuStyle(.borderlessButton).fixedSize()
            }
            Button {
                let spot = selected ?? .right
                editing = Rule(spot: spot, gesture: Gesture.available(for: spot).first ?? .tap,
                               mods: [.control], action: ActionSpec())
            } label: { Label("Add gesture", systemImage: "plus") }
            .buttonStyle(.borderedProminent).tint(accent)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Spacer()
            Image(systemName: "hand.tap").font(.system(size: 34)).foregroundStyle(.secondary)
            Text(selected == nil ? "No gestures yet" : "Nothing assigned to \(selected!.title.lowercased())")
                .font(.headline)
            Text("Add one, or pick a ready-made setup from Presets.").foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: Trackpad map

private struct TrackpadMap: View {
    @Binding var selected: Spot?
    @ObservedObject private var store = RuleStore.shared
    @ObservedObject private var live = Live.shared

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height
            let f = CGFloat(Settings.shared.edgeWidth.fraction)
            let wx = f * W, hy = f * 1.4 * H, cx = f * 1.1 * W, cy = f * 1.4 * 1.1 * H
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 26)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(RoundedRectangle(cornerRadius: 26).stroke(Color.secondary.opacity(0.35), lineWidth: 1.5))
                zone(.left, CGRect(x: 0, y: cy, width: wx, height: H - 2 * cy))
                zone(.right, CGRect(x: W - wx, y: cy, width: wx, height: H - 2 * cy))
                zone(.top, CGRect(x: cx, y: 0, width: W - 2 * cx, height: hy))
                zone(.bottom, CGRect(x: cx, y: H - hy, width: W - 2 * cx, height: hy))
                zone(.topLeft, CGRect(x: 0, y: 0, width: cx, height: cy))
                zone(.topRight, CGRect(x: W - cx, y: 0, width: cx, height: cy))
                zone(.bottomLeft, CGRect(x: 0, y: H - cy, width: cx, height: cy))
                zone(.bottomRight, CGRect(x: W - cx, y: H - cy, width: cx, height: cy))
                HStack(spacing: 12) {
                    chip(.threeFinger, "3 fingers")
                    chip(.fourFinger, "4 fingers")
                }
                .frame(width: W, height: H)
            }
        }
        .aspectRatio(1.646, contentMode: .fit)
    }

    private func zone(_ spot: Spot, _ r: CGRect) -> some View {
        let count = store.rules.filter { $0.spot == spot }.count
        let isSelected = selected == spot
        let isLive = live.activeSpot == spot
        let fill: Color = isLive ? accent.opacity(0.75)
            : isSelected ? accent.opacity(0.40)
            : count > 0 ? accent.opacity(0.16) : Color.secondary.opacity(0.07)
        return ZStack {
            RoundedRectangle(cornerRadius: 9).fill(fill)
            RoundedRectangle(cornerRadius: 9).stroke(isSelected ? accent : Color.clear, lineWidth: 2)
            if count > 0 {
                Text("\(count)").font(.caption.weight(.bold)).foregroundStyle(isLive ? .white : accent)
            }
        }
        .frame(width: r.width, height: r.height)
        .offset(x: r.minX, y: r.minY)
        .contentShape(Rectangle())
        .onTapGesture { selected = isSelected ? nil : spot }
        .help(spot.title)
        .animation(.easeOut(duration: 0.12), value: isLive)
    }

    private func chip(_ spot: Spot, _ label: String) -> some View {
        let count = store.rules.filter { $0.spot == spot }.count
        let isSelected = selected == spot
        let isLive = live.activeSpot == spot
        return Text(count > 0 ? "\(label) · \(count)" : label)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Capsule().fill(isLive ? accent.opacity(0.7) : isSelected ? accent.opacity(0.35) : count > 0 ? accent.opacity(0.16) : Color.secondary.opacity(0.1)))
            .overlay(Capsule().stroke(isSelected ? accent : .clear, lineWidth: 2))
            .onTapGesture { selected = isSelected ? nil : spot }
    }
}

// MARK: Rule row

private struct RuleRow: View {
    @ObservedObject private var ent = Entitlements.shared
    let rule: Rule
    let toggle: () -> Void
    let edit: () -> Void
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: rule.action.kind.symbol)
                .font(.title3).foregroundStyle(accent).frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: 8).fill(accent.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(rule.action.title).font(.body.weight(.medium)).lineLimit(1)
                    if !ent.allows(rule) {
                        Label("Pro", systemImage: "lock.fill").font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(accent.opacity(0.18))).foregroundStyle(accent)
                    }
                }
                HStack(spacing: 6) {
                    Text(rule.summary).font(.caption).foregroundStyle(.secondary)
                    if rule.isAppScoped { AppScopeTag(rule: rule) }
                }
                if !rule.action.isComplete {
                    Text("Needs a setting: finish it in the editor").font(.caption).foregroundStyle(.orange)
                }
            }
            Spacer()
            Button(action: edit) { Image(systemName: "pencil") }.buttonStyle(.borderless)
            Button(action: remove) { Image(systemName: "trash") }.buttonStyle(.borderless)
            Toggle("", isOn: Binding(get: { rule.enabled }, set: { _ in toggle() })).labelsHidden()
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
        .opacity(rule.enabled && ent.allows(rule) ? 1 : 0.5)
        .onTapGesture(count: 2, perform: edit)
    }
}

// MARK: Presets

private struct PresetsView: View {
    @ObservedObject private var store = RuleStore.shared
    @ObservedObject private var ent = Entitlements.shared

    private func isAdded(_ p: Preset) -> Bool {
        p.rules.allSatisfy { r in
            store.rules.contains { $0.spot == r.spot && $0.gesture == r.gesture && $0.mods == r.mods && $0.action.kind == r.action.kind }
        }
    }

    var body: some View {
        ScrollView {
            PresetLinkBar().padding([.horizontal, .top], 20)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                ForEach(Presets.all) { p in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: p.symbol).font(.title2).foregroundStyle(accent).frame(width: 34)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(p.title).font(.headline)
                            Text(p.detail).font(.callout).foregroundStyle(.secondary)
                            Spacer(minLength: 4)
                            if !ent.isPro {
                                Button { NSWorkspace.shared.open(Entitlements.buyURL) } label: { Label("Pro", systemImage: "lock.fill") }
                                    .buttonStyle(.bordered)
                            } else if isAdded(p) {
                                Label("Added", systemImage: "checkmark.circle.fill").font(.callout).foregroundStyle(.green)
                            } else {
                                Button("Add") {
                                    p.rules.forEach { var r = $0; r.id = UUID(); store.upsert(r) }
                                }
                                .buttonStyle(.borderedProminent).tint(accent)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14).frame(minHeight: 130, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
                    .contextMenu { Button("Copy link") { _ = PresetLink.copy(p.rules, title: p.title) } }
                }
            }
            .padding(20)
        }
    }
}

// MARK: Settings

private struct SettingsView: View {
    @ObservedObject private var ent = Entitlements.shared
    @State private var tick = 0
    @ObservedObject private var store = RuleStore.shared
    private let s = Settings.shared

    private func bind(_ get: @escaping () -> Bool, _ set: @escaping (Bool) -> Void) -> Binding<Bool> {
        Binding(get: { _ = tick; return get() }, set: { set($0); tick += 1 })
    }

    var body: some View {
        Form {
            Section("Feel") {
                Picker("Edge width", selection: Binding(get: { _ = tick; return s.edgeWidth }, set: { s.edgeWidth = $0; tick += 1 })) {
                    ForEach(EdgeWidth.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Toggle("Haptic feedback", isOn: bind({ s.haptics }, { s.haptics = $0 }))
                Toggle("Freeze the pointer while sliding volume or brightness", isOn: bind({ s.freezeCursor }, { s.freezeCursor = $0 }))
                Toggle("Precision mode (sliders move at half speed)", isOn: bind({ s.precision }, { s.precision = $0 }))
                Toggle("Use Magic Mouse (Pro, experimental)", isOn: bind({ s.useMagicMouse }, { s.useMagicMouse = $0; MultitouchBridge.shared.start() }))
                    .disabled(!Entitlements.shared.isPro)
                Toggle("Check GitHub once a day for a new version", isOn: bind({ s.checkUpdates }, { s.checkUpdates = $0 }))
                Toggle("Show EdgeSlide's own level overlay", isOn: bind({ s.showOverlay }, { s.showOverlay = $0 }))
                Toggle("Brightness follows the display under the pointer (external monitors via DDC) · Pro",
                       isOn: bind({ s.externalBrightness }, { s.externalBrightness = $0 }))
                    .disabled(!ent.isPro)
            }
            Section("App") {
                Toggle("Launch at login", isOn: bind({ LoginItem.isEnabled }, { LoginItem.set($0) }))
                Toggle("Open this window when EdgeSlide starts", isOn: bind({ s.showHomeAtLaunch }, { s.showHomeAtLaunch = $0 }))
            }
            Section("Paused in these apps") {
                let apps = s.pausedApps.sorted()
                if apps.isEmpty { Text("None. Use “Pause in …” from the menu-bar icon.").foregroundStyle(.secondary) }
                ForEach(apps, id: \.self) { id in
                    HStack {
                        Text(id)
                        Spacer()
                        Button("Resume") { var set = s.pausedApps; set.remove(id); s.pausedApps = set; tick += 1 }
                    }
                }
            }
            Section("Your gestures") {
                HStack {
                    Button("Export…") { exportRules() }.disabled(!ent.isPro)
                    Button("Import…") { importRules() }.disabled(!ent.isPro)
                    if !ent.isPro { Text("Export and import are Pro").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    Button("Reset to defaults", role: .destructive) {
                        store.resetToDefaults(); s.resetToDefaults(); tick += 1
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func exportRules() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "EdgeSlide gestures.json"
        if panel.runModal() == .OK, let url = panel.url, let data = store.exportData() { try? data.write(to: url) }
    }

    private func importRules() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url, let data = try? Data(contentsOf: url) else { return }
        if !store.importData(data, replace: false) { NSSound.beep() }
    }
}


// MARK: Pro / licence

private struct LicenseView: View {
    @ObservedObject private var ent = Entitlements.shared
    @State private var key = ""
    @State private var failed = false

    private let free = [
        "Slide an edge for volume, brightness or switching apps",
        "Any modifier key combination to arm a slide",
        "Swap which edge does what",
        "Haptics, pointer freeze, precision mode, edge width",
        "Pause in chosen apps, launch at login",
        "The live trackpad map",
    ]
    private let pro = [
        "Build your own gestures: taps, double and triple taps, press and hold, flicks",
        "Corners, plus three- and four-finger taps",
        "Scrub video like the old Touch Bar, keyboard backlight, scroll, skip tracks",
        "Move a window or hold-and-drag with an edge slide",
        "Different gestures in different apps",
        "Open any app, website, file or folder",
        "Run shell commands and Shortcuts, press any keyboard shortcut",
        "System actions: Mission Control, lock, screenshots, dark mode and more",
        "External monitor brightness over DDC",
        "30 ready-made presets, share them as links, export and import",
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if ent.isPro {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.seal.fill").font(.largeTitle).foregroundStyle(accent)
                        VStack(alignment: .leading) {
                            Text(ent.tier == .admin ? "Owner licence active" : "Pro is active").font(.title3.weight(.semibold))
                            Text("Everything is unlocked, for good. Thank you.").foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Remove key") { ent.deactivate() }
                    }
                    .padding(16).background(RoundedRectangle(cornerRadius: 14).fill(accent.opacity(0.12)))
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Unlock Pro, $5 once").font(.title3.weight(.semibold))
                        Text("No subscription. One key, for life, on up to 3 Macs.").foregroundStyle(.secondary)
                        HStack {
                            Button("Get Pro") { NSWorkspace.shared.open(Entitlements.buyURL) }
                                .buttonStyle(.borderedProminent).tint(accent).controlSize(.large)
                        }
                        HStack {
                            TextField("Paste your key  (EDGE-PRO-…)", text: $key)
                                .textFieldStyle(.roundedBorder).font(.system(.body, design: .monospaced))
                            Button("Activate") { failed = !ent.activate(key); if !failed { key = "" } }
                                .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                        if failed { Label("That key isn't valid. Check you copied all of it.", systemImage: "xmark.circle.fill").foregroundStyle(.red).font(.callout) }
                    }
                    .padding(16).background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
                }
                HStack(alignment: .top, spacing: 16) {
                    column("Free", "$0", free, tint: .secondary)
                    column("Pro", "$5 once", pro, tint: accent)
                }
            }
            .padding(20)
        }
    }

    private func column(_ title: String, _ price: String, _ items: [String], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { Text(title).font(.headline); Spacer(); Text(price).font(.callout).foregroundStyle(tint) }
            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "checkmark").foregroundStyle(tint).font(.caption.weight(.bold)).padding(.top, 3)
                    Text(item).font(.callout)
                }
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
    }
}
