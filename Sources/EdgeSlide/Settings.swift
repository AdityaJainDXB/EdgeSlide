import Foundation

enum EdgeWidth: String, CaseIterable {
    case narrow, standard, wide

    var title: String { rawValue.capitalized }

    /// Fraction of the trackpad width taken by a side edge.
    var fraction: Float {
        switch self {
        case .narrow: 0.06
        case .standard: 0.09
        case .wide: 0.13
        }
    }
}

/// Global preferences. What each gesture does lives in RuleStore.
final class Settings {
    static let shared = Settings()
    private let d = UserDefaults.standard

    private func flag(_ key: String, _ fallback: Bool) -> Bool { d.object(forKey: key) as? Bool ?? fallback }

    var enabled: Bool {
        get { flag("enabled", true) }
        set { d.set(newValue, forKey: "enabled") }
    }

    var edgeWidth: EdgeWidth {
        get { d.string(forKey: "edgeWidth").flatMap(EdgeWidth.init(rawValue:)) ?? .standard }
        set { d.set(newValue.rawValue, forKey: "edgeWidth") }
    }

    var haptics: Bool {
        get { flag("haptics", true) }
        set { d.set(newValue, forKey: "haptics") }
    }

    var freezeCursor: Bool {
        get { flag("freezeCursor", true) }
        set { d.set(newValue, forKey: "freezeCursor") }
    }

    /// Half-speed sliders for fine control.
    var precision: Bool {
        get { flag("precision", false) }
        set { d.set(newValue, forKey: "precision") }
    }

    /// Brightness follows the display under the cursor; external monitors use DDC.
    var externalBrightness: Bool {
        get { flag("externalBrightness", false) }
        set { d.set(newValue, forKey: "externalBrightness") }
    }

    /// macOS already draws its own volume/brightness indicator, so ours is opt-in.
    var checkUpdates: Bool {
        get { flag("checkUpdates", true) }
        set { d.set(newValue, forKey: "checkUpdates") }
    }

    var showOverlay: Bool {
        get { flag("showOverlay", false) }
        set { d.set(newValue, forKey: "showOverlay") }
    }

    var showHomeAtLaunch: Bool {
        get { flag("showHomeAtLaunch", true) }
        set { d.set(newValue, forKey: "showHomeAtLaunch") }
    }

    var pausedApps: Set<String> {
        get { Set(d.stringArray(forKey: "pausedApps") ?? []) }
        set { d.set(Array(newValue), forKey: "pausedApps") }
    }

    /// Magic Mouse gestures (untested on hardware), off by default.
    var useMagicMouse: Bool {
        get { flag("useMagicMouse", false) }
        set { d.set(newValue, forKey: "useMagicMouse") }
    }

    func resetToDefaults() {
        for key in ["enabled", "edgeWidth", "haptics", "freezeCursor", "precision",
                    "externalBrightness", "checkUpdates", "showOverlay", "showHomeAtLaunch", "pausedApps", "useMagicMouse"] {
            d.removeObject(forKey: key)
        }
    }
}
