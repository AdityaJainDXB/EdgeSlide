import Foundation

// Magic Mouse support. UNTESTED ON HARDWARE: written and compile-checked without a
// Magic Mouse to try it on. Family ids, the surface's coordinate range and how often
// a resting hand produces touches are all assumptions until someone tries it.
//
// The mouse gets its own GestureEngine and shares the trackpad's rules: the left and
// right sides of the shell act as the left and right edges, the nose as the top edge,
// the back as the bottom edge, and two-finger flicks as before. Frames are remapped
// so the mouse's narrow edge strips land in the engine's edge zones.

enum MagicMouse {
    /// MTDeviceGetFamilyID values reported for Magic Mouse models (community-documented,
    /// not from Apple). The portrait-surface check below catches any model not listed.
    static let familyIDs: Set<Int32> = [112, 113]

    private typealias MTFamily = @convention(c) (UnsafeRawPointer, UnsafeMutablePointer<Int32>) -> Int32

    /// True when the device looks like a Magic Mouse. Any lookup that fails counts as "no".
    static func isMouse(_ device: UnsafeRawPointer, handle: UnsafeMutableRawPointer, width: Int32, height: Int32) -> Bool {
        if let sym = dlsym(handle, "MTDeviceGetFamilyID") {
            var family: Int32 = 0
            let err = unsafeBitCast(sym, to: MTFamily.self)(device, &family)
            if err == 0, familyIDs.contains(family) { return true }
        }
        // Trackpads are landscape; the mouse's touch surface is portrait.
        return width > 0 && height > 0 && height > width
    }

    /// Share of the mouse's width that counts as a side edge, and of its length for nose and back.
    private static let sideBand: Float = 0.22
    private static let endBand: Float = 0.15

    /// Stretches the mouse's edge bands onto the trackpad-shaped zones the engine expects.
    /// Points outside 0...1 or not finite are dropped rather than trusted.
    static func remap(_ points: [TouchPoint], edgeFraction w: Float) -> [TouchPoint] {
        let h = w * 1.4
        return points.compactMap { p in
            guard p.x.isFinite, p.y.isFinite, (-0.05...1.05).contains(p.x), (-0.05...1.05).contains(p.y) else { return nil }
            var q = p
            q.x = stretch(min(max(p.x, 0), 1), band: sideBand, target: w)
            q.y = stretch(min(max(p.y, 0), 1), band: endBand, target: h)
            return q
        }
    }

    /// Maps [0, band] onto [0, target], [1-band, 1] onto [1-target, 1], and the middle linearly between.
    private static func stretch(_ v: Float, band: Float, target: Float) -> Float {
        guard band > 0, band < 0.5, target > 0, target < 0.5 else { return v }
        if v <= band { return v / band * target }
        if v >= 1 - band { return 1 - (1 - v) / band * target }
        return target + (v - band) / (1 - 2 * band) * (1 - 2 * target)
    }
}
