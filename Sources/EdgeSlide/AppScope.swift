import AppKit
import SwiftUI
import UniformTypeIdentifiers

// Per-app gesture sets: a Rule can be limited to one app (by bundle id).

extension Rule {
    var isAppScoped: Bool { appID != nil }

    /// True for everywhere rules, and for scoped rules when their app is frontmost.
    var appliesInFrontApp: Bool {
        guard let id = appID else { return true }
        return NSWorkspace.shared.frontmostApplication?.bundleIdentifier == id
    }

    /// Same trigger (spot, gesture, keys and app scope), different rule.
    func sameTrigger(as o: Rule) -> Bool {
        id != o.id && spot == o.spot && gesture == o.gesture && mods == o.mods && appID == o.appID
    }
}

/// "App" row for the rule editor: Everywhere, a running app, or any app via an open panel.
struct AppScopePicker: View {
    @Binding var rule: Rule
    private static let everywhere = "__everywhere__"

    private var running: [(id: String, name: String)] {
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { a -> (String, String)? in
                guard let id = a.bundleIdentifier, id != Bundle.main.bundleIdentifier,
                      seen.insert(id).inserted else { return nil }
                return (id, a.localizedName ?? id)
            }
            .sorted { $0.1.localizedCaseInsensitiveCompare($1.1) == .orderedAscending }
            .map { (id: $0.0, name: $0.1) }
    }

    var body: some View {
        let apps = running
        Picker("App", selection: Binding<String>(
            get: { rule.appID ?? Self.everywhere },
            set: { v in
                if v == Self.everywhere { rule.appID = nil; rule.appName = nil }
                else if let a = apps.first(where: { $0.id == v }) { rule.appID = a.id; rule.appName = a.name }
            })) {
            Text("Everywhere").tag(Self.everywhere)
            if let id = rule.appID, !apps.contains(where: { $0.id == id }) {
                Text(rule.appName ?? id).tag(id)
            }
            Divider()
            ForEach(apps, id: \.id) { Text($0.name).tag($0.id) }
        }
        HStack {
            Spacer()
            Button("Choose another app…") { choose() }.buttonStyle(.link)
        }
    }

    private func choose() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.application]
        p.directoryURL = URL(fileURLWithPath: "/Applications")
        guard p.runModal() == .OK, let url = p.url, let b = Bundle(url: url),
              let id = b.bundleIdentifier else { return }
        rule.appID = id
        rule.appName = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }
}

/// Small name tag for the rules list.
struct AppScopeTag: View {
    let rule: Rule
    var body: some View {
        if let name = rule.appName ?? rule.appID {
            Label(name, systemImage: "app.dashed").font(.caption2.weight(.semibold))
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Capsule().fill(Color.secondary.opacity(0.18)))
                .foregroundStyle(.secondary).lineLimit(1)
        }
    }
}
