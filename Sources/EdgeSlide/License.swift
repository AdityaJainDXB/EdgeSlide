import CryptoKit
import Foundation

enum Tier: Int, Comparable {
    case free = 0, pro = 1, admin = 3   // admin: never sold, unlocks everything

    static func < (a: Tier, b: Tier) -> Bool { a.rawValue < b.rawValue }
    var name: String {
        switch self {
        case .free: "Free"
        case .pro: "Pro"
        case .admin: "Owner"
        }
    }
}

/// Signed lifetime keys, checked offline.
///
/// A key looks like `EDGE-PRO-XXXXXX-XXXXXX-…`: a 12-byte payload (version, tier, 8-byte key id,
/// issue day) followed by its 64-byte Ed25519 signature, in Crockford base32. The private key
/// lives only on the licence server (server/license-worker); the app holds the public half.
enum LicenseKey {
    static let publicKeyHex = "c3f950e8d6830c035cdb05166877612f168358f3a6e5e61e412f0b454b717046"

    private static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")

    static func decodeBase32(_ text: String) -> Data? {
        var bits = 0, value = 0
        var out = Data()
        for ch in text.uppercased() {
            let c: Character = ch == "O" ? "0" : (ch == "I" || ch == "L") ? "1" : ch
            guard let idx = alphabet.firstIndex(of: c) else { return nil }
            value = (value << 5) | idx
            bits += 5
            if bits >= 8 {
                bits -= 8
                out.append(UInt8((value >> bits) & 0xFF))
            }
        }
        return out
    }

    /// The 8-byte key id (hex) inside a genuine key, or nil.
    static func keyID(_ raw: String) -> String? {
        var text = raw.uppercased().filter { !$0.isWhitespace }
        guard text.hasPrefix("EDGE-"), verify(raw) != nil else { return nil }
        text.removeFirst(5)
        guard let dash = text.firstIndex(of: "-") else { return nil }
        text = String(text[text.index(after: dash)...]).replacingOccurrences(of: "-", with: "")
        guard let bytes = decodeBase32(text), bytes.count >= 12 else { return nil }
        return bytes.prefix(12).dropFirst(2).map { String(format: "%02x", $0) }.joined()
    }

    /// The tier a key proves, or nil when it is not a genuine key.
    static func verify(_ raw: String) -> Tier? {
        var text = raw.uppercased().filter { !$0.isWhitespace }
        guard text.hasPrefix("EDGE-") else { return nil }
        text.removeFirst(5)
        // Drop the tier word (PRO / ADM), then the group dashes.
        guard let dash = text.firstIndex(of: "-") else { return nil }
        text = String(text[text.index(after: dash)...]).replacingOccurrences(of: "-", with: "")
        guard let bytes = decodeBase32(text), bytes.count >= 76 else { return nil }
        let payload = bytes.prefix(12), signature = bytes.dropFirst(12).prefix(64)
        guard payload.first == 1,
              let keyData = Data(hexString: publicKeyHex),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData),
              key.isValidSignature(signature, for: payload) else { return nil }
        return Tier(rawValue: Int(payload[payload.startIndex + 1]))
    }
}

private extension Data {
    init?(hexString: String) {
        guard hexString.count % 2 == 0 else { return nil }
        var data = Data(capacity: hexString.count / 2)
        var index = hexString.startIndex
        while index < hexString.endIndex {
            let next = hexString.index(index, offsetBy: 2)
            guard let byte = UInt8(hexString[index..<next], radix: 16) else { return nil }
            data.append(byte)
            index = next
        }
        self = data
    }
}

/// What this Mac is allowed to do. Free keeps the core: sliding the edges for volume,
/// brightness and app switching. Everything else is Pro.
final class Entitlements: ObservableObject {
    static let shared = Entitlements()
    static let buyURL = URL(string: "https://adityajaindxb.github.io/EdgeSlide/pro.html")!

    private let storeKey = "license.key"
    @Published private(set) var tier: Tier = .free

    var isPro: Bool { tier >= .pro }
    var storedKey: String { UserDefaults.standard.string(forKey: storeKey) ?? "" }

    init() {
        if let key = UserDefaults.standard.string(forKey: storeKey), let t = LicenseKey.verify(key) { tier = t }
    }

    @discardableResult
    func activate(_ key: String) -> Bool {
        guard let t = LicenseKey.verify(key) else { return false }
        UserDefaults.standard.set(key.trimmingCharacters(in: .whitespacesAndNewlines), forKey: storeKey)
        tier = t
        if t == .pro { Task { @MainActor in await OnlineChecks.shared.checkLicense() } }
        return true
    }

    func deactivate() {
        UserDefaults.standard.removeObject(forKey: storeKey)
        tier = .free
    }

    /// The free tier: slide an edge for volume, brightness or app switching.
    static func isFree(_ rule: Rule) -> Bool {
        rule.gesture == .slide && rule.spot.isEdge
            && [.volume, .brightness, .switchApps].contains(rule.action.kind)
    }

    func allows(_ rule: Rule) -> Bool { isPro || Self.isFree(rule) }
}
