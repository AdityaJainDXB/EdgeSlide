import AppKit
import CoreAudio

/// Volume (CoreAudio), brightness (DisplayServices), media keys and synthetic input.
final class SystemControls {
    static let shared = SystemControls()

    private typealias GetBrightness = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightness = @convention(c) (UInt32, Float) -> Int32
    private var getB: GetBrightness?
    private var setB: SetBrightness?

    init() {
        if let h = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW) {
            if let g = dlsym(h, "DisplayServicesGetBrightness") { getB = unsafeBitCast(g, to: GetBrightness.self) }
            if let s = dlsym(h, "DisplayServicesSetBrightness") { setB = unsafeBitCast(s, to: SetBrightness.self) }
        }
    }

    // MARK: Volume

    private func outputDevice() -> AudioObjectID? {
        var id = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        let err = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id)
        return err == noErr && id != kAudioObjectUnknown ? id : nil
    }

    // 'vmvc': the virtual main volume the system volume keys drive.
    private func volumeAddress() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: 0x766D7663,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    func volume() -> Float? {
        guard let dev = outputDevice() else { return nil }
        var addr = volumeAddress()
        var v: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &v) == noErr ? v : nil
    }

    func setVolume(_ value: Float) {
        guard let dev = outputDevice() else { return }
        var addr = volumeAddress()
        var v = Float32(min(max(value, 0), 1))
        AudioObjectSetPropertyData(dev, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
        if v > 0 { setMuted(false) }
    }

    private func muteAddress() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    func isMuted() -> Bool {
        guard let dev = outputDevice() else { return false }
        var addr = muteAddress()
        var m: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &m) == noErr && m != 0
    }

    func setMuted(_ muted: Bool) {
        guard let dev = outputDevice() else { return }
        var addr = muteAddress()
        var m: UInt32 = muted ? 1 : 0
        AudioObjectSetPropertyData(dev, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &m)
    }

    func toggleMute() {
        let now = !isMuted()
        setMuted(now)
        HUD.shared.show(symbol: now ? "speaker.slash.fill" : "speaker.wave.2.fill",
                        level: now ? 0 : volume() ?? 0)
    }

    // MARK: Brightness

    private func builtInDisplay() -> CGDirectDisplayID {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var n: UInt32 = 0
        CGGetActiveDisplayList(8, &ids, &n)
        return ids.prefix(Int(n)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }

    private func displayUnderCursor() -> CGDirectDisplayID {
        let mouse = NSEvent.mouseLocation
        for screen in NSScreen.screens where NSMouseInRect(mouse, screen.frame, false) {
            if let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
                return n.uint32Value
            }
        }
        return CGMainDisplayID()
    }

    /// The display a brightness slide should change: the one under the cursor when it is
    /// external and DDC control is switched on, otherwise the built-in panel.
    func brightnessTarget() -> CGDirectDisplayID {
        let hovered = displayUnderCursor()
        if Settings.shared.externalBrightness, Entitlements.shared.isPro, CGDisplayIsBuiltin(hovered) == 0 { return hovered }
        return builtInDisplay()
    }

    func brightness(of display: CGDirectDisplayID) -> Float? {
        if CGDisplayIsBuiltin(display) == 0 { return DDC.shared.brightness(of: display) }
        guard let getB else { return nil }
        var v: Float = 0
        return getB(display, &v) == 0 ? v : nil
    }

    func setBrightness(_ value: Float, of display: CGDirectDisplayID) {
        let v = min(max(value, 0), 1)
        if CGDisplayIsBuiltin(display) == 0 { DDC.shared.setBrightness(v, of: display) }
        else { _ = setB?(display, v) }
    }

    // MARK: Keyboard backlight (CoreBrightness)

    private typealias KBGet = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias KBSet = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool
    private lazy var keyboard: (client: NSObject, id: UInt64)? = {
        dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW)
        guard let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return nil }
        let client = cls.init()
        let sel = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard client.responds(to: sel),
              let ids = client.perform(sel)?.takeRetainedValue() as? [NSNumber],
              let id = ids.first else { return nil }
        return (client, id.uint64Value)
    }()

    var hasKeyboardBacklight: Bool { keyboard != nil }

    func keyboardBrightness() -> Float? {
        guard let kb = keyboard else { return nil }
        let sel = NSSelectorFromString("brightnessForKeyboard:")
        guard let m = class_getInstanceMethod(type(of: kb.client), sel) else { return nil }
        let get = unsafeBitCast(method_getImplementation(m), to: KBGet.self)
        return get(kb.client, sel, kb.id)
    }

    func setKeyboardBrightness(_ value: Float) {
        guard let kb = keyboard else { return }
        let sel = NSSelectorFromString("setBrightness:forKeyboard:")
        guard let m = class_getInstanceMethod(type(of: kb.client), sel) else { return }
        let set = unsafeBitCast(method_getImplementation(m), to: KBSet.self)
        _ = set(kb.client, sel, min(max(value, 0), 1), kb.id)
    }

    // MARK: Video scrubbing

    /// Left/Right arrows seek in YouTube, QuickTime, VLC, IINA and most other players.
    func scrub(forward: Bool) {
        let code: CGKeyCode = forward ? 124 : 123
        key(code, down: true)
        key(code, down: false)
    }

    // MARK: Synthetic input (needs Accessibility)

    func postMediaKey(_ key: Int32) {
        for down in [true, false] {
            let state: Int32 = down ? 0xA : 0xB
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                data1: Int((key << 16) | (state << 8)), data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    func playPause() { postMediaKey(16) }
    func nextTrack() { postMediaKey(17) }
    func previousTrack() { postMediaKey(18) }

    /// A private event source keeps the physical Control/Option you are holding for the gesture
    /// from leaking into the keystrokes we send.
    private static let keySource = CGEventSource(stateID: .privateState)

    func key(_ code: CGKeyCode, down: Bool, flags: CGEventFlags = []) {
        let e = CGEvent(keyboardEventSource: Self.keySource, virtualKey: code, keyDown: down)
        e?.flags = flags
        e?.post(tap: .cghidEventTap)
    }

    func screenshotToolbar() {
        key(23, down: true, flags: [.maskCommand, .maskShift])
        key(23, down: false, flags: [.maskCommand, .maskShift])
    }

    func middleClick() {
        guard let loc = CGEvent(source: nil)?.location else { return }
        for type in [CGEventType.otherMouseDown, .otherMouseUp] {
            let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: loc, mouseButton: .center)
            e?.setIntegerValueField(.mouseEventButtonNumber, value: 2)
            e?.post(tap: .cghidEventTap)
        }
    }

    // App switcher: hold Command, step with Tab / Shift-Tab, release on lift.
    func appSwitcherBegin() { key(55, down: true, flags: .maskCommand) }
    func appSwitcherStep(forward: Bool) {
        let flags: CGEventFlags = forward ? .maskCommand : [.maskCommand, .maskShift]
        key(48, down: true, flags: flags)
        key(48, down: false, flags: flags)
    }
    func appSwitcherEnd() { key(55, down: false) }
}
