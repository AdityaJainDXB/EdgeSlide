import AppKit

private final class LevelBar: NSView {
    var level: CGFloat = 0 { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        let track = NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2)
        NSColor.white.withAlphaComponent(0.25).setFill()
        track.fill()
        var fill = bounds
        fill.size.width = max(bounds.height, bounds.width * level)
        NSColor.white.setFill()
        NSBezierPath(roundedRect: fill, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
    }
}

/// Small translucent level overlay in the top-right corner.
final class HUD {
    static let shared = HUD()

    private let panel: NSPanel
    private let icon = NSImageView(frame: NSRect(x: 16, y: 14, width: 28, height: 28))
    private let bar = LevelBar(frame: NSRect(x: 54, y: 24, width: 130, height: 8))
    private let note = NSTextField(labelWithString: "")
    private var hideWork: DispatchWorkItem?
    private static let barSize = NSSize(width: 200, height: 56)
    private static let noteSize = NSSize(width: 380, height: 64)

    init() {
        let size = NSSize(width: 200, height: 56)
        panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]

        let fx = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        fx.material = .hudWindow
        fx.blendingMode = .behindWindow
        fx.state = .active
        fx.wantsLayer = true
        fx.layer?.cornerRadius = 16
        fx.layer?.masksToBounds = true
        icon.contentTintColor = .white
        fx.addSubview(icon)
        fx.addSubview(bar)
        note.textColor = .white
        note.font = .systemFont(ofSize: 12, weight: .medium)
        note.maximumNumberOfLines = 3
        note.lineBreakMode = .byWordWrapping
        note.isHidden = true
        fx.addSubview(note)
        panel.contentView = fx
    }

    /// A short text note (for things the user must fix, such as a browser setting).
    /// Shown even when the level overlay is turned off, because it explains why a gesture did nothing.
    func showNote(symbol: String, text: String, seconds: Double = 5) {
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        bar.isHidden = true
        note.isHidden = false
        note.stringValue = text
        panel.setContentSize(Self.noteSize)
        panel.contentView?.setFrameSize(Self.noteSize)
        note.frame = NSRect(x: 54, y: 8, width: Self.noteSize.width - 66, height: Self.noteSize.height - 16)
        icon.frame.origin.y = (Self.noteSize.height - 28) / 2
        present(for: seconds)
    }

    /// Icon only, no level bar (for actions that have no level, such as a seek fallback).
    func showIcon(symbol: String) {
        guard Settings.shared.showOverlay else { return }
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        bar.isHidden = true
        note.isHidden = true
        panel.setContentSize(NSSize(width: 64, height: 56))
        panel.contentView?.setFrameSize(NSSize(width: 64, height: 56))
        icon.frame.origin = NSPoint(x: 18, y: 14)
        present(for: 1.1)
    }

    func show(symbol: String, level: Float) {
        guard Settings.shared.showOverlay else { return }
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        bar.level = CGFloat(min(max(level, 0), 1))
        bar.isHidden = false
        note.isHidden = true
        panel.setContentSize(Self.barSize)
        panel.contentView?.setFrameSize(Self.barSize)
        icon.frame = NSRect(x: 16, y: 14, width: 28, height: 28)
        present(for: 1.1)
    }

    private func present(for seconds: Double) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        if let f = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: f.maxX - panel.frame.width - 16,
                                         y: f.maxY - panel.frame.height - 12))
        }
        panel.alphaValue = 1
        panel.orderFrontRegardless()

        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.25
                self?.panel.animator().alphaValue = 0
            }, completionHandler: { self?.panel.orderOut(nil) })
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }
}
