import CoreGraphics
import Foundation

/// Stops the pointer from moving while an edge slide is in progress.
/// An active event tap drops mouse-move events; CGAssociate is a second line of defence.
final class CursorFreezer {
    static let shared = CursorFreezer()
    fileprivate var active = false
    fileprivate var tap: CFMachPort?

    func freeze() {
        ensureTap()
        active = true
        CGAssociateMouseAndMouseCursorPosition(0)
    }

    func release() {
        active = false
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    private func ensureTap() {
        guard tap == nil else { return }
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let t = CursorFreezer.shared.tap { CGEvent.tapEnable(tap: t, enable: true) }
                    return Unmanaged.passUnretained(event)
                }
                return CursorFreezer.shared.active ? nil : Unmanaged.passUnretained(event)
            }, userInfo: nil)
        guard let tap else { return }
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }
}
