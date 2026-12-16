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
    private var hideWork: DispatchWorkItem?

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
        panel.contentView = fx
    }

    func show(symbol: String, level: Float) {
        guard Settings.shared.showOverlay else { return }
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        bar.level = CGFloat(min(max(level, 0), 1))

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
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1, execute: work)
    }
}
