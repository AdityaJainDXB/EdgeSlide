import AppKit

/// Turns raw trackpad frames into gestures, then looks each one up in the rule store.
///
///  - a gesture must *start* inside a zone with one finger (or tap with 3/4 fingers)
///  - a second finger cancels a slide and blocks until everything lifts
///  - zones with no rule for the keys you are holding are ignored completely
///  - resting palms and typing never start anything
final class GestureEngine {
    /// Each engine (trackpad, Magic Mouse) owns its drag state, so one cannot release the other's.
    private let drag = PointerDrag()
    private let settings = Settings.shared
    private let store = RuleStore.shared
    private let controls = SystemControls.shared
    private let runner = ActionRunner.shared
    private let hud = HUD.shared
    private let live = Live.shared
    private let debug = ProcessInfo.processInfo.environment["EDGESLIDE_DEBUG"] != nil

    private static let palmSize: Float = 2.0
    private static let engageDistance: Float = 0.03
    private static let engageDelay = 0.03
    private static let tapMaxDuration = 0.28
    private static let tapMaxTravel: Float = 0.03
    private static let tapWindow = 0.4
    private static let tapResolveDelay = 0.32
    private static let longPressDelay = 0.55
    private static let flickDistance: Float = 0.10
    private static let flickMaxDuration = 0.45

    private struct Track {
        var spot: Spot
        var mods: Set<Modifier>
        var start: (x: Float, y: Float)
        var last: (x: Float, y: Float)
        var t0: Double
        var smooth: Float
        var slide: Rule?
        var maxTravel: Float = 0
        var engaged = false
        var frozen = false
        var longPressFired = false
        var level: Float = 0
        var applied: Float = 0
        var accumulator: Float = 0
        var display: CGDirectDisplayID = 0
        var smoother: LevelSmoother?
        var kind: ActionKind { slide?.action.kind ?? .none }
    }

    private var track: Track?
    private var blocked = false
    private var wasEmpty = true
    private var longPressWork: DispatchWorkItem?

    private struct TapState { var count = 0; var last = 0.0; var mods: Set<Modifier> = [] }
    private var taps: [Spot: TapState] = [:]
    private var tapTimers: [Spot: DispatchWorkItem] = [:]

    // Three / four finger taps
    private var multiPeak = 0
    private var multiStart: Double?
    private var multiOrigin: (x: Float, y: Float) = (0, 0)
    private var multiTravel: Float = 0
    private var multiAborted = false
    private var multiFired = false

    // MARK: Frames

    func process(_ touches: [TouchPoint], at now: Double) {
        let active = touches.filter { $0.state == 3 || $0.state == 4 }

        guard settings.enabled, !isPausedForFrontApp() else {
            cancelTrack()
            wasEmpty = active.isEmpty
            return
        }

        trackMultiFinger(active, now)

        if active.isEmpty {
            finish(now)
            wasEmpty = true
            blocked = false
            return
        }

        let beginning = wasEmpty
        wasEmpty = false

        if active.count >= 2 {
            cancelTrack()
            blocked = true
            return
        }

        let t = active[0]
        if beginning { begin(t, now) }
        guard !blocked, var tr = track else { return }

        if tr.spot.isCorner, !tr.engaged, hypot(t.x - tr.start.x, t.y - tr.start.y) > Self.engageDistance {
            convertCorner(&tr, to: t)
        }
        tr.last = (t.x, t.y)
        let vertical = tr.spot.isVertical
        tr.maxTravel = max(tr.maxTravel, hypot(t.x - tr.start.x, t.y - tr.start.y))

        // Low-pass the finger position so jitter never reaches the level.
        let axis = vertical ? t.y : t.x
        let smoothed = tr.smooth + (axis - tr.smooth) * 0.35
        let delta = smoothed - tr.smooth
        tr.smooth = smoothed

        if !tr.engaged, tr.slide != nil, tr.kind.isContinuous {
            let travel = vertical ? abs(t.y - tr.start.y) : abs(t.x - tr.start.x)
            if travel > Self.engageDistance, now - tr.t0 > Self.engageDelay { engage(&tr) }
        }
        if tr.engaged { slide(&tr, delta: delta, vertical: vertical) }
        track = tr
    }

    // MARK: Begin / engage / slide / finish

    private func begin(_ t: TouchPoint, _ now: Double) {
        let zone = spot(at: t.x, y: t.y)
        let mods = heldModifiers()
        let typed = recentlyTyped()
        if debug {
            print(String(format: "begin x=%.3f y=%.3f size=%.3f zone=%@ mods=%@ typed=%d",
                         t.x, t.y, t.size, zone?.rawValue ?? "none", mods.symbols, typed ? 1 : 0))
        }
        guard let spot = zone, !typed, t.size < Self.palmSize else { blocked = true; return }

        guard store.hasAnyRule(spot, mods) else {
            blocked = true
            if store.existsAnywhere(spot) {
                live.message = "\(spot.title): hold the keys that gesture needs, then try again."
            }
            return
        }

        var tr = Track(spot: spot, mods: mods, start: (t.x, t.y), last: (t.x, t.y), t0: now,
                       smooth: spot.isVertical ? t.y : t.x)
        tr.slide = store.rule(spot, .slide, mods)
        live.activeSpot = spot
        if let slideRule = tr.slide, slideRule.action.kind.isContinuous { freezeIfNeeded(&tr) }
        track = tr
        scheduleLongPress(spot, mods, now)
    }

    private func freezeIfNeeded(_ tr: inout Track) {
        guard settings.freezeCursor, !tr.frozen,
              [.volume, .brightness, .keyboardBrightness].contains(tr.kind) else { return }
        CursorFreezer.shared.freeze()
        tr.frozen = true
    }

    /// A drag that starts in a corner becomes a slide on whichever edge it runs along.
    private func convertCorner(_ tr: inout Track, to t: TouchPoint) {
        let vertical = abs(t.y - tr.start.y) > abs(t.x - tr.start.x)
        let leftSide = tr.spot == .topLeft || tr.spot == .bottomLeft
        let topSide = tr.spot == .topLeft || tr.spot == .topRight
        let edge: Spot = vertical ? (leftSide ? .left : .right) : (topSide ? .top : .bottom)
        tr.spot = edge
        tr.slide = store.rule(edge, .slide, tr.mods)
        tr.smooth = vertical ? tr.start.y : tr.start.x
        live.activeSpot = edge
        freezeIfNeeded(&tr)
    }

    private func engage(_ tr: inout Track) {
        tr.engaged = true
        tr.accumulator = 0
        switch tr.kind {
        case .volume: tr.level = controls.volume() ?? 0
        case .brightness:
            tr.display = controls.brightnessTarget()
            tr.level = controls.brightness(of: tr.display) ?? 0.5
            if CGDisplayIsBuiltin(tr.display) != 0 {
                let display = tr.display
                tr.smoother = LevelSmoother(start: tr.level) { [controls] in controls.setBrightness($0, of: display) }
            }
        case .keyboardBrightness:
            tr.level = controls.keyboardBrightness() ?? 0
            tr.smoother = LevelSmoother(start: tr.level) { [controls] in controls.setKeyboardBrightness($0) }
        case .scrubVideo: VideoScrubber.shared.reset()
        case .switchApps: controls.appSwitcherBegin()
        case .moveWindow: drag.beginMoveWindow()
        case .holdClickDrag: drag.beginHold()
        default: break
        }
        tr.applied = tr.level
        live.message = "\(tr.mods.symbols) \(tr.spot.title) → \(tr.kind.title)"
    }

    private func slide(_ tr: inout Track, delta: Float, vertical: Bool) {
        switch tr.kind {
        case .volume, .brightness, .keyboardBrightness:
            let gain: Float = settings.precision ? 0.5 : 1.0
            let before = tr.level
            tr.level = min(max(tr.level + delta * gain, 0), 1)
            let atEnd = (tr.level == 0 || tr.level == 1) && tr.level != tr.applied
            guard abs(tr.level - tr.applied) >= (tr.smoother == nil ? 0.008 : 0.001) || atEnd else { return }
            tr.applied = tr.level
            switch tr.kind {
            case .volume:
                controls.setVolume(tr.level)
                hud.show(symbol: tr.level == 0 ? "speaker.fill" : "speaker.wave.2.fill", level: tr.level)
            case .brightness:
                if let smoother = tr.smoother { smoother.move(to: tr.level) }
                else { controls.setBrightness(tr.level, of: tr.display) }
                hud.show(symbol: "sun.max.fill", level: tr.level)
            default:
                tr.smoother?.move(to: tr.level)
                hud.show(symbol: "light.max", level: tr.level)
            }
            if Int(tr.level * 16) != Int(before * 16) { haptic() }
        case .switchApps:
            tr.accumulator += delta
            guard abs(tr.accumulator) >= 0.08 else { return }
            controls.appSwitcherStep(forward: tr.accumulator > 0)
            tr.accumulator = 0
            haptic()
        case .scrubVideo:
            let gain: Float = settings.precision ? 0.4 : 1.0
            let seconds = delta * gain * VideoScrubber.secondsPerUnit
            VideoScrubber.shared.scrub(seconds: Double(seconds))
            // A tick for every 5 s scrubbed, the same step the arrow keys take.
            tr.accumulator += seconds
            if abs(tr.accumulator) >= 5 {
                tr.accumulator = tr.accumulator.truncatingRemainder(dividingBy: 5)
                haptic()
            }
        case .mediaSkip:
            tr.accumulator += delta
            guard abs(tr.accumulator) >= 0.12 else { return }
            if tr.accumulator > 0 { controls.nextTrack() } else { controls.previousTrack() }
            tr.accumulator = 0
            haptic()
        case .scroll:
            let pixels = delta * 1400
            if vertical { controls.scroll(dx: 0, dy: -pixels) } else { controls.scroll(dx: pixels, dy: 0) }
        case .moveWindow: drag.moveWindow(by: CGFloat(delta), vertical: vertical)
        case .holdClickDrag: drag.holdDrag(by: CGFloat(delta), vertical: vertical)
        default:
            break
        }
    }

    private func finish(_ now: Double) {
        guard let tr = track else { return }
        endAction(tr)
        track = nil
        longPressWork?.cancel()
        live.activeSpot = nil
        guard !tr.engaged, !tr.longPressFired else { return }

        let duration = now - tr.t0
        if duration < Self.tapMaxDuration, tr.maxTravel < Self.tapMaxTravel {
            registerTap(tr.spot, tr.mods, now)
            return
        }
        let dx = tr.last.x - tr.start.x, dy = tr.last.y - tr.start.y
        if duration < Self.flickMaxDuration, max(abs(dx), abs(dy)) >= Self.flickDistance {
            let g: Gesture = abs(dy) > abs(dx) ? (dy > 0 ? .flickUp : .flickDown) : (dx > 0 ? .flickRight : .flickLeft)
            if let rule = store.rule(tr.spot, g, tr.mods) { fire(rule) }
        }
    }

    /// Lets go of a held click or window move (sleep, fast user switching, another app coming to the front).
    func cancelDragIfActive() {
        if let tr = track, tr.engaged, tr.kind == .moveWindow || tr.kind == .holdClickDrag { cancelTrack() }
    }

    private func cancelTrack() {
        longPressWork?.cancel()
        if let tr = track { endAction(tr) }
        track = nil
        live.activeSpot = nil
    }

    private func endAction(_ tr: Track) {
        tr.smoother?.finish()
        if tr.frozen { CursorFreezer.shared.release() }
        if tr.engaged, tr.kind == .switchApps { controls.appSwitcherEnd() }
        if tr.engaged, tr.kind == .moveWindow || tr.kind == .holdClickDrag { drag.releaseAll() }
    }

    /// Always re-attach the cursor, even when the app quits mid-slide.
    func shutdown() {
        cancelTrack()
        CursorFreezer.shared.release()
    }

    // MARK: Long press

    private func scheduleLongPress(_ spot: Spot, _ mods: Set<Modifier>, _ t0: Double) {
        longPressWork?.cancel()
        guard store.rule(spot, .longPress, mods) != nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, var tr = self.track, tr.t0 == t0, !tr.engaged,
                  tr.maxTravel < Self.tapMaxTravel,
                  let rule = self.store.rule(tr.spot, .longPress, tr.mods) else { return }
            tr.longPressFired = true
            self.track = tr
            self.fire(rule)
        }
        longPressWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.longPressDelay, execute: work)
    }

    // MARK: Taps

    private func registerTap(_ spot: Spot, _ mods: Set<Modifier>, _ now: Double) {
        var state = taps[spot] ?? TapState()
        state.count = (state.count > 0 && now - state.last < Self.tapWindow) ? state.count + 1 : 1
        state.last = now
        state.mods = mods
        tapTimers[spot]?.cancel()

        let maxCount = store.maxTapCount(spot, mods)
        guard maxCount > 0 else { taps[spot] = nil; return }

        if state.count >= maxCount {
            taps[spot] = nil
            fireTap(spot, count: state.count, mods: mods)
            return
        }
        taps[spot] = state
        let work = DispatchWorkItem { [weak self] in
            guard let self, let s = self.taps[spot] else { return }
            self.taps[spot] = nil
            self.fireTap(spot, count: s.count, mods: s.mods)
        }
        tapTimers[spot] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.tapResolveDelay, execute: work)
    }

    private func fireTap(_ spot: Spot, count: Int, mods: Set<Modifier>) {
        let gesture: Gesture = [.tap, .doubleTap, .tripleTap][min(max(count, 1), 3) - 1]
        if let rule = store.rule(spot, gesture, mods) { fire(rule) }
    }

    private func trackMultiFinger(_ active: [TouchPoint], _ now: Double) {
        let n = active.count
        if n >= 3 {
            if n > 4 { multiAborted = true }
            if n > multiPeak {
                multiPeak = n
                if multiStart == nil { multiStart = now; multiOrigin = centroid(active) }
            } else if multiStart != nil {
                let c = centroid(active)
                multiTravel = max(multiTravel, hypot(c.x - multiOrigin.x, c.y - multiOrigin.y))
            }
        } else if let start = multiStart, !multiFired {
            multiFired = true
            if !multiAborted, now - start < 0.3, multiTravel < 0.04 {
                registerTap(multiPeak == 3 ? .threeFinger : .fourFinger, heldModifiers(), now)
            }
        }
        if n == 0 {
            multiPeak = 0; multiStart = nil; multiTravel = 0; multiAborted = false; multiFired = false
        }
    }

    // MARK: Firing

    private func fire(_ rule: Rule) {
        guard rule.action.isComplete else { return }
        live.message = "\(rule.summary) → \(rule.action.title)"
        haptic()
        runner.run(rule.action)
    }

    // MARK: Helpers

    private func centroid(_ pts: [TouchPoint]) -> (x: Float, y: Float) {
        (pts.map(\.x).reduce(0, +) / Float(pts.count), pts.map(\.y).reduce(0, +) / Float(pts.count))
    }

    private func spot(at x: Float, y: Float) -> Spot? {
        let w = settings.edgeWidth.fraction
        let h = w * 1.4              // the trackpad is shorter than it is wide
        let cx = w * 1.1, cy = h * 1.1
        let left = x <= cx, right = x >= 1 - cx, bottom = y <= cy, top = y >= 1 - cy
        if left && top { return .topLeft }
        if right && top { return .topRight }
        if left && bottom { return .bottomLeft }
        if right && bottom { return .bottomRight }
        if x <= w { return .left }
        if x >= 1 - w { return .right }
        if y <= h { return .bottom }
        if y >= 1 - h { return .top }
        return nil
    }

    private func heldModifiers() -> Set<Modifier> {
        let f = CGEventSource.flagsState(.combinedSessionState)
        var held = Set<Modifier>()
        for m in Modifier.allCases where f.contains(m.flag) { held.insert(m) }
        return held
    }

    private func recentlyTyped() -> Bool {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < 0.4
    }

    private func isPausedForFrontApp() -> Bool {
        guard let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else { return false }
        return settings.pausedApps.contains(id)
    }

    private func haptic() {
        guard settings.haptics else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }
}
