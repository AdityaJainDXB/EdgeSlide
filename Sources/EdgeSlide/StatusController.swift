import AppKit
import ServiceManagement

private final class BlockItem: NSMenuItem {
    private let block: () -> Void

    init(_ title: String, checked: Bool = false, block: @escaping () -> Void) {
        self.block = block
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
        state = checked ? .on : .off
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func fire() { block() }
}

/// The menu-bar icon. Everything configurable lives in the home window.
final class StatusController: NSObject, NSMenuDelegate {
    private let settings = Settings.shared
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()

    override init() {
        super.init()
        item.button?.image = Self.menuBarGlyph()
        menu.delegate = self
        item.menu = menu
    }

    /// Trackpad outline with a filled right-edge slider; a template so macOS tints it.
    private static func menuBarGlyph() -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 16), flipped: false) { _ in
            NSColor.black.setStroke()
            let pad = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 1.5, width: 17, height: 13), xRadius: 3.5, yRadius: 3.5)
            pad.lineWidth = 1.4
            pad.stroke()
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 13.2, y: 4, width: 2.6, height: 8), xRadius: 1.3, yRadius: 1.3).fill()
            NSBezierPath(ovalIn: NSRect(x: 12.1, y: 7.6, width: 4.8, height: 4.8)).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "EdgeSlide"
        return image
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !AXIsProcessTrusted() {
            menu.addItem(BlockItem("Allow Accessibility access…") {
                _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
            })
            menu.addItem(.separator())
        }
        menu.addItem(BlockItem("Open EdgeSlide…") { HomeWindow.shared.show() })
        menu.addItem(.separator())
        menu.addItem(BlockItem("Enabled", checked: settings.enabled) { [self] in settings.enabled.toggle() })

        if let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier,
           id != Bundle.main.bundleIdentifier {
            let paused = settings.pausedApps.contains(id)
            menu.addItem(BlockItem("Pause in \(app.localizedName ?? id)", checked: paused) { [self] in
                var set = settings.pausedApps
                if paused { set.remove(id) } else { set.insert(id) }
                settings.pausedApps = set
            })
        }
        menu.addItem(.separator())
        menu.addItem(BlockItem("Quit EdgeSlide") { NSApp.terminate(nil) })
    }
}

enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch { NSSound.beep() }
    }
}
