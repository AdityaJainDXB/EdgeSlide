import AppKit
import ApplicationServices

/// Slide-driven pointer actions: move a window, or hold the mouse button down and drag.
///
/// Move window uses the Accessibility API (AXPosition on the window under the pointer) rather than
/// faking a title-bar drag. A synthetic drag needs the title bar to be found and hit, which differs
/// per app (toolbars, full-size content, tabs) and fails on windows with hidden title bars; setting
/// AXPosition works on any movable window and never leaves a button held if the app quits mid-slide.
///
/// Hold click and drag posts leftMouseDown at the start of the slide, leftMouseDragged as the pointer
/// follows the slide, and leftMouseUp at the end.
///
/// An edge slide is one-dimensional, so a vertical edge moves things up and down and a horizontal
/// edge moves them left and right.
final class PointerDrag {
    static let shared = PointerDrag()

    /// Screen points of pointer or window travel for a full-length slide (delta 1.0).
    static let pixelsPerUnit: CGFloat = 1400

    private var window: AXUIElement?
    private var windowOrigin = CGPoint.zero
    private var travelled = CGPoint.zero   // cumulative offset since the slide began
    private var pointer = CGPoint.zero
    private var holding = false

    // MARK: Move window

    func beginMoveWindow() {
        window = nil
        travelled = .zero
        guard AXIsProcessTrusted(), let loc = CGEvent(source: nil)?.location else { return }
        var found: AXUIElement?
        var hit: AXUIElement?
        if AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(loc.x), Float(loc.y), &hit) == .success,
           let hit { found = Self.enclosingWindow(of: hit) }
        if found == nil, let app = NSWorkspace.shared.frontmostApplication {
            let ax = AXUIElementCreateApplication(app.processIdentifier)
            var ref: CFTypeRef?
            if AXUIElementCopyAttributeValue(ax, kAXFocusedWindowAttribute as CFString, &ref) == .success,
               let ref, CFGetTypeID(ref) == AXUIElementGetTypeID() {
                found = (ref as! AXUIElement)
            }
        }
        guard let w = found, let origin = Self.position(of: w) else { return }
        window = w
        windowOrigin = origin
    }

    func moveWindow(by delta: CGFloat, vertical: Bool) {
        guard let w = window else { return }
        // Touch y grows upward, screen y grows downward.
        if vertical { travelled.y -= delta * Self.pixelsPerUnit } else { travelled.x += delta * Self.pixelsPerUnit }
        var p = CGPoint(x: windowOrigin.x + travelled.x, y: windowOrigin.y + travelled.y)
        if let v = AXValueCreate(.cgPoint, &p) {
            AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, v)
        }
    }

    func endMoveWindow() { window = nil }

    private static func enclosingWindow(of element: AXUIElement) -> AXUIElement? {
        var current: AXUIElement? = element
        for _ in 0..<12 {
            guard let e = current else { return nil }
            var role: CFTypeRef?
            if AXUIElementCopyAttributeValue(e, kAXRoleAttribute as CFString, &role) == .success,
               (role as? String) == kAXWindowRole as String { return e }
            var parent: CFTypeRef?
            guard AXUIElementCopyAttributeValue(e, kAXParentAttribute as CFString, &parent) == .success,
                  let parent, CFGetTypeID(parent) == AXUIElementGetTypeID() else { return nil }
            current = (parent as! AXUIElement)
        }
        return nil
    }

    private static func position(of w: AXUIElement) -> CGPoint? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(w, kAXPositionAttribute as CFString, &ref) == .success,
              let ref, CFGetTypeID(ref) == AXValueGetTypeID() else { return nil }
        var p = CGPoint.zero
        return AXValueGetValue(ref as! AXValue, .cgPoint, &p) ? p : nil
    }

    // MARK: Hold click and drag

    func beginHold() {
        guard !holding, let loc = CGEvent(source: nil)?.location else { return }
        pointer = loc
        holding = true
        post(.leftMouseDown, at: loc)
    }

    func holdDrag(by delta: CGFloat, vertical: Bool) {
        guard holding else { return }
        if vertical { pointer.y -= delta * Self.pixelsPerUnit } else { pointer.x += delta * Self.pixelsPerUnit }
        pointer = Self.clamped(pointer)
        post(.leftMouseDragged, at: pointer)
    }

    /// Safe to call at any time: only releases a button this object pressed.
    func endHold() {
        guard holding else { return }
        holding = false
        post(.leftMouseUp, at: pointer)
    }

    private func post(_ type: CGEventType, at p: CGPoint) {
        let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: p, mouseButton: .left)
        e?.setIntegerValueField(.mouseEventClickState, value: 1)
        e?.post(tap: .cghidEventTap)
    }

    private static func clamped(_ p: CGPoint) -> CGPoint {
        var bounds = CGRect.null
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var n: UInt32 = 0
        CGGetActiveDisplayList(16, &ids, &n)
        for id in ids.prefix(Int(n)) { bounds = bounds.union(CGDisplayBounds(id)) }
        guard !bounds.isNull else { return p }
        return CGPoint(x: min(max(p.x, bounds.minX), bounds.maxX - 1), y: min(max(p.y, bounds.minY), bounds.maxY - 1))
    }

    /// Call from any teardown path (cancel, quit) to make sure nothing stays held.
    func releaseAll() { endHold(); endMoveWindow() }
}
