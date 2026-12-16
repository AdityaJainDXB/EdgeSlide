import Foundation

/// The only two things EdgeSlide ever sends over the network, both optional to a free user:
///  1. Pro users: once a day, the key's id and a random per-Mac id go to the licence server, which answers whether the
///     key was refunded or is on too many Macs. If the server cannot be reached nothing changes.
///  2. Everyone (can be switched off in Settings): one request to GitHub for the latest release number.
/// Touches, gestures, settings and personal data are never sent.
@MainActor
final class OnlineChecks: ObservableObject {
    static let shared = OnlineChecks()
    static let licenseServer = URL(string: "https://edgeslide-licenses.adityajain1225.workers.dev")!
    static let releasesURL = URL(string: "https://api.github.com/repos/AdityaJainDXB/EdgeSlide/releases/latest")!

    @Published var updateVersion: String?

    private let d = UserDefaults.standard
    var deviceID: String {
        if let id = d.string(forKey: "device.id") { return id }
        let id = UUID().uuidString
        d.set(id, forKey: "device.id")
        return id
    }

    func start() {
        Task { await runDaily() }
        Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.runDaily() }
        }
    }

    private func runDaily() async {
        let now = Date().timeIntervalSince1970
        if now - d.double(forKey: "check.last") < 22 * 3600 { return }
        d.set(now, forKey: "check.last")
        if Entitlements.shared.tier == .pro { _ = await checkLicense() }
        if Settings.shared.checkUpdates { await checkUpdate() }
    }

    /// Returns nil when the server could not be reached, otherwise whether the key is still good.
    @discardableResult
    func checkLicense() async -> Bool? {
        guard let id = LicenseKey.keyID(Entitlements.shared.storedKey) else { return nil }
        var req = URLRequest(url: Self.licenseServer.appendingPathComponent("check"), timeoutInterval: 10)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["keyId": id, "device": deviceID])
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let ok = json["ok"] as? Bool else { return nil }
        if !ok {
            Entitlements.shared.deactivate()
            Live.shared.message = (json["reason"] as? String) == "devices"
                ? "This key is already on 3 Macs, so Pro is off here. Remove it from one, or write to support."
                : "This key was refunded, so Pro is off."
        }
        return ok
    }

    private func checkUpdate() async {
        var req = URLRequest(url: Self.releasesURL, timeoutInterval: 10)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String else { return }
        let latest = tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
        let mine = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        if latest.compare(mine, options: .numeric) == .orderedDescending { updateVersion = latest }
    }
}
